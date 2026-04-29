module app_support;

import std.file : exists, remove;
import std.format : format;
import std.math : sqrt, sin, cos;
import std.stdio;
import linear;
import opencl_compute;

class SimulationSettings {
    float[] semiMajorAxes;
    float[] eccentricities;
    float[] inclinations;
    float[] trueAnomalies;
    float[] raans;
    float[] argPeriapsis;
    float[] masses;
    float[] rockInnerAu;
    float[] rockOuterAu;
    float[] rockInclinationDeg;
    int[] rockCounts;
    float[] rockSizes;
    // Shared buffer where the integrator publishes the latest BodyCL[] state
    BodyCL[] latestBodies;
    float latestTime;
    string[] planetTextures;
    float speedMultiplier;
    bool restartRequested;
    bool exitRequested;
    bool paused;

    this(float[] semiMajorAxes,
         float[] eccentricities,
         float[] inclinations,
         float[] trueAnomalies,
         float[] raans,
         float[] argPeriapsis,
         float[] masses,
         string[] planetTextures = []) {
        this.semiMajorAxes = semiMajorAxes.dup;
        this.eccentricities = eccentricities.dup;
        this.inclinations = inclinations.dup;
        this.trueAnomalies = trueAnomalies.dup;
        this.raans = raans.dup;
        this.argPeriapsis = argPeriapsis.dup;
        this.masses = masses.dup;
        this.planetTextures = planetTextures.dup;
        rockInnerAu = [];
        rockOuterAu = [];
        rockInclinationDeg = [];
        rockCounts = [];
        rockSizes = [];
        speedMultiplier = 1.0f;
        restartRequested = false;
        exitRequested = false;
        paused = false;
    }
}

// Generate BodyCL entries for rock fields
BodyCL[] generateRockBodies(float[] innerAu,
                            float[] outerAu,
                            float[] inclinationDeg,
                            int[] counts,
                            float[] sizes,
                            float metersPerAu,
                            float centralMass,
                            float G)
{
    import std.math : sin, cos, PI;
    import std.random : uniform;
    BodyCL[] rocks;
    if (innerAu.length == 0) return rocks;

    const float rockMass = 1e12f; // kg

    for (size_t f = 0; f < innerAu.length; ++f) {
        float minAu = innerAu[f];
        float maxAu = f < outerAu.length ? outerAu[f] : minAu;
        float incDeg = f < inclinationDeg.length ? inclinationDeg[f] : 0.0f;
        int fieldCount = f < counts.length ? counts[f] : 300;
        if (fieldCount <= 0) fieldCount = 0;
        if (minAu <= 0.0f || maxAu <= 0.0f) continue;
        if (maxAu < minAu) {
            float t = minAu; minAu = maxAu; maxAu = t;
        }
        float incRad = incDeg * PI / 180.0f;

        float sinI = sin(incRad);
        float cosI = cos(incRad);
        vec3 normal = vec3(0.0f, sinI, cosI);
        vec3 basisU = Normalize(Cross(vec3(1.0f, 0.0f, 0.0f), normal));
        // Fallback if cross is degenerate
        if (Magnitude(basisU) < 1e-6f) {
            basisU = Normalize(Cross(vec3(0.0f, 1.0f, 0.0f), normal));
        }
        vec3 basisV = Cross(normal, basisU);

        float minR = minAu * metersPerAu;
        float maxR = maxAu * metersPerAu;

        for (int i = 0; i < fieldCount; ++i) {
            float phase = uniform(0.0f, 2.0f * PI);
            float radius = uniform(minR, maxR);
            float radialJitter = uniform(-0.15f, 0.15f) * metersPerAu;
            float adjustedRadius = radius + radialJitter;
            if (adjustedRadius < minR) adjustedRadius = minR;
            if (adjustedRadius > maxR) adjustedRadius = maxR;
            float thickness = uniform(-0.03f, 0.03f) * metersPerAu;

            vec3 u = basisU * (adjustedRadius * cos(phase)) + basisV * (adjustedRadius * sin(phase));
            vec3 pos3 = u + normal * thickness;

            // Circular speed magnitude for central mass
            float rmag = Magnitude(pos3);
            float vmag = (rmag > 0.0f) ? sqrt(G * centralMass / rmag) : 0.0f;
            // Tangential direction = normalize(cross(normal, radial_unit))
            vec3 radialUnit = (rmag > 0.0f) ? (pos3 / rmag) : vec3(1.0f, 0.0f, 0.0f);
            vec3 tang = Normalize(Cross(normal, radialUnit));
            vec3 vel3 = tang * vmag;

            Float4 p = Float4(pos3.x, pos3.y, pos3.z, 0);
            Float4 v = Float4(vel3.x, vel3.y, vel3.z, 0);
            rocks ~= BodyCL(p, v, Float2(rockMass, 0));
        }
    }

    return rocks;
}

float clampEccentricity(float value) {
    if (value < 0.0f) {
        return 0.0f;
    }
    if (value >= 1.0f) {
        return 0.999f;
    }
    return value;
}

void cleanupStaleBodyFiles(size_t expectedBodies, string outPath) {
    import std.path : stripExtension;
    string prefix = stripExtension(outPath);
    for (size_t i = expectedBodies; ; i++) {
        string bodyFile = format("%s_body%d.csv", prefix, i);
        if (!exists(bodyFile)) {
            break;
        }
        try {
            remove(bodyFile);
        } catch (Exception e) {
            writeln("Failed to remove stale body file: ", bodyFile, " (", e.msg, ")");
        }
    }
}

void orbitalStateFromElements(float semiMajorAxis,
                              float eccentricity,
                              float inclinationRad,
                              float trueAnomalyRad,
                              float raanRad,
                              float argPeriapsisRad,
                              float centralMass,
                              float G,
                              out Float4 position,
                              out Float4 velocity) {
    float e = clampEccentricity(eccentricity);
    float p = semiMajorAxis * (1.0f - e * e);
    float r = p / (1.0f + e * cos(trueAnomalyRad));
    float speedFactor = sqrt(G * centralMass / p);
    float sinI = sin(inclinationRad);
    float cosI = cos(inclinationRad);
    float sinOmega = sin(raanRad);
    float cosOmega = cos(raanRad);
    float sinArg = sin(argPeriapsisRad);
    float cosArg = cos(argPeriapsisRad);
    float sinF = sin(trueAnomalyRad);
    float cosF = cos(trueAnomalyRad);

    float xOrbital = r * cosF;
    float yOrbital = r * sinF;
    float vxOrbital = -speedFactor * sinF;
    float vyOrbital = speedFactor * (e + cosF);

    float xPeri = xOrbital * cosArg - yOrbital * sinArg;
    float yPeri = xOrbital * sinArg + yOrbital * cosArg;
    float vxPeri = vxOrbital * cosArg - vyOrbital * sinArg;
    float vyPeri = vxOrbital * sinArg + vyOrbital * cosArg;

    float xInc = xPeri;
    float yInc = yPeri * cosI;
    float zInc = yPeri * sinI;
    float vxInc = vxPeri;
    float vyInc = vyPeri * cosI;
    float vzInc = vyPeri * sinI;

    float x = xInc * cosOmega - yInc * sinOmega;
    float y = xInc * sinOmega + yInc * cosOmega;
    float z = zInc;
    float vx = vxInc * cosOmega - vyInc * sinOmega;
    float vy = vxInc * sinOmega + vyInc * cosOmega;
    float vz = vzInc;

    position = Float4(x, y, z, 0);
    velocity = Float4(vx, vy, vz, 0);
}
