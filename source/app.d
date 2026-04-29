/// @file: 01_simple_triangle/app.d

import app_gui;
import app_support;
import graphics_app;
import opencl_abstraction;
import opencl_compute;
import std.stdio;
import std.math : PI;
import linear;
import core.thread;
import core.atomic;
import core.time : dur;
import gtk.Main;

/// Program entry point
/// NOTE: When debugging, this is '_Dmain'
void main(string[] args)
{
    auto retVal = LoadOpenCLLib();
    const float metersPerAu = 1.495978707e11f;
    const float degToRad = PI / 180.0f;
    const float earthMassKg = 5.972e24f;
    float[] semiMajorAxes = [1.0f * metersPerAu, 1.524f * metersPerAu];
    float[] eccentricities = [0.0f, 0.0f];
    float[] inclinations = [0.0f, 0.0f];
    float[] trueAnomalies = [0.0f, 0.0f];
    float[] raans = [0.0f, 0.0f];
    float[] argPeriapsis = [0.0f, 0.0f];
    float[] masses = [earthMassKg, 0.107f * earthMassKg];

    auto settings = new SimulationSettings(semiMajorAxes,
                                           eccentricities,
                                           inclinations,
                                           trueAnomalies,
                                           raans,
                                           argPeriapsis,
                                           masses);
    bool gtkAvailable = setupSettingsWindow(settings, args, metersPerAu, degToRad, earthMassKg);

    while (true) {
        float[] currentA;
        float[] currentE;
        float[] currentI;
        float[] currentF;
        float[] currentRaan;
        float[] currentArg;
        float[] currentMasses;
        bool exitRequested = false;
        synchronized (settings) {
            currentA = settings.semiMajorAxes.dup;
            currentE = settings.eccentricities.dup;
            currentI = settings.inclinations.dup;
            currentF = settings.trueAnomalies.dup;
            currentRaan = settings.raans.dup;
            currentArg = settings.argPeriapsis.dup;
            currentMasses = settings.masses.dup;
            exitRequested = settings.exitRequested;
        }

        if (exitRequested) {
            break;
        }

        shared bool keepIntegrating = true;

        // Start the integrator in a background thread so rendering can begin immediately.
        auto integratorThread = new Thread({
            BodyCL[] solarSystem;
            solarSystem ~= BodyCL(Float4(0, 0, 0, 0), Float4(0, 0, 0, 0), Float2(1.989e30, 0));

            auto planetCount = currentA.length;
            foreach (i; 0 .. planetCount) {
                if (currentA[i] <= 0.0f) {
                    continue;
                }
                Float4 planetPos;
                Float4 planetVel;
                orbitalStateFromElements(currentA[i],
                                         currentE[i],
                                         currentI[i],
                                         i < currentF.length ? currentF[i] : 0.0f,
                                         currentRaan[i],
                                         currentArg[i],
                                         1.989e30f,
                                         6.674e-11f,
                                         planetPos,
                                         planetVel);
                float massKg = earthMassKg;
                if (i < currentMasses.length) {
                    massKg = currentMasses[i];
                }
                if (massKg <= 0.0f) {
                    massKg = earthMassKg;
                }
                solarSystem ~= BodyCL(planetPos, planetVel, Float2(massKg, 0));
            }

            float metersPerAu = 1.495978707e11f;
            synchronized (settings) {
                if (settings.rockInnerAu.length > 0) {
                    auto rockBodies = generateRockBodies(settings.rockInnerAu,
                                                         settings.rockOuterAu,
                                                         settings.rockInclinationDeg,
                                                         settings.rockCounts,
                                                         settings.rockSizes,
                                                         metersPerAu,
                                                         1.989e30f,
                                                         6.674e-11f);
                    if (rockBodies.length > 0) {
                        solarSystem ~= rockBodies; // append rocks after planets
                    }
                }
                // Publish initial state so renderer can immediately use it
                settings.latestBodies = solarSystem.dup;
                settings.latestTime = 0.0f;
            }

            float dt = 86400.0f;
            float t = 0.0f;
            // write planet-only files (do not create files for rocks)
            appendTimestepToFiles(solarSystem[0 .. planetCount], t, "assets/solar_system_year_body");

            while (atomicLoad(keepIntegrating)) {
                bool paused = false;
                float speedMultiplier = 1.0f;
                synchronized (settings) {
                    paused = settings.paused;
                    speedMultiplier = settings.speedMultiplier;
                }
                if (paused) {
                    Thread.sleep(dur!"msecs"(50));
                    continue;
                }
                solarSystem = runLeapfrogNBodyStep(solarSystem, dt, 6.674e-11f, 1e6f);
                t += dt;
                synchronized (settings) {
                    settings.latestBodies = solarSystem.dup;
                    settings.latestTime = t;
                }
                // Append planet-only timesteps to CSV files
                appendTimestepToFiles(solarSystem[0 .. planetCount], t, "assets/solar_system_year_body");
                if (speedMultiplier < 0.1f) {
                    speedMultiplier = 0.1f;
                }
                auto sleepMs = cast(int)(12.0f / speedMultiplier);
                if (sleepMs < 1) sleepMs = 1;
                Thread.sleep(dur!"msecs"(sleepMs));
            }
        });
        integratorThread.start();

        // Start the graphics app and pump GTK events during the loop.
        static vec3 savedEye;
        static vec3 savedForward;
        static vec3 savedUp;
        static vec3 savedRight;
        static bool hasCameraState = false;

        GraphicsApp app = GraphicsApp(960,720);
        if (hasCameraState) {
            app.mCamera.mEyePosition = savedEye;
            app.mCamera.mForwardVector = savedForward;
            app.mCamera.mUpVector = savedUp;
            app.mCamera.mRightVector = savedRight;
            app.mCamera.UpdateViewMatrix();
        }
        app.SetupScene(settings);
        while (app.mGameIsRunning) {
            bool paused = false;
            float speedMultiplier = 1.0f;
            synchronized (settings) {
                paused = settings.paused;
                speedMultiplier = settings.speedMultiplier;
            }
            if (gtkAvailable) {
                // Pump all pending GTK events so focus and button clicks work.
                while (Main.eventsPending()) {
                    Main.iterationDo(false);
                }
            }
            app.SetPlaybackSpeed(speedMultiplier);
            if (paused) {
                // Keep processing input and render a static frame while paused.
                app.Input();
                app.Render();
                Thread.sleep(dur!"msecs"(16));
            } else {
                app.AdvanceFrame(settings);
            }

            bool shouldRestart = false;
            bool shouldExit = false;
            synchronized (settings) {
                shouldRestart = settings.restartRequested;
                shouldExit = settings.exitRequested;
            }
            if (shouldRestart || shouldExit) {
                app.mGameIsRunning = false;
            }
        }

        if (app.mCamera !is null) {
            savedEye = app.mCamera.mEyePosition;
            savedForward = app.mCamera.mForwardVector;
            savedUp = app.mCamera.mUpVector;
            savedRight = app.mCamera.mRightVector;
            hasCameraState = true;
        }

        atomicStore(keepIntegrating, false);
        integratorThread.join();

        bool shouldRestart = false;
        bool shouldExit = false;
        synchronized (settings) {
            shouldRestart = settings.restartRequested;
            shouldExit = settings.exitRequested;
            settings.restartRequested = false;
        }

        if (!gtkAvailable || !shouldRestart || shouldExit) {
            break;
        }
    }
}
