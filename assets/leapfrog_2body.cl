#pragma OPENCL EXTENSION cl_khr_fp64 : enable

typedef struct {
    float4 r;   // position: (x,y,z, unused)
    float4 v;   // velocity: (vx,vy,vz, unused)
    float  m;   // mass
    float  pad; // padding to keep alignment nicer (optional)
} Body;

inline float4 accel_pair(float4 ri, float4 rj, float mj, float G, float eps2)
{
    float4 dr = rj - ri;
    float r2  = dr.x*dr.x + dr.y*dr.y + dr.z*dr.z + eps2;
    float invr = native_rsqrt(r2);
    float invr3 = invr*invr*invr;
    return (G * mj * invr3) * dr;
}

// bodies[2*i]   = star
// bodies[2*i+1] = planet
__kernel void leapfrog_2body(__global Body* bodies,
                                  const float dt,
                                  const float G,
                                  const float eps2)
{
    int i = get_global_id(0);
    int s_idx = 2*i;
    int p_idx = 2*i + 1;

    Body star   = bodies[s_idx];
    Body planet = bodies[p_idx];

    // a(t) from current positions
    float4 a_star   = accel_pair(star.r,   planet.r, planet.m, G, eps2);
    float4 a_planet = accel_pair(planet.r, star.r,   star.m,   G, eps2);

    // Kick: v(t+dt/2) = v(t) + a(t)*dt/2
    star.v   += a_star   * (0.5 * dt);
    planet.v += a_planet * (0.5 * dt);

    // Drift: r(t+dt) = r(t) + v(t+dt/2)*dt
    star.r   += star.v   * dt;
    planet.r += planet.v * dt;

    // a(t+dt) from updated positions
    a_star   = accel_pair(star.r,   planet.r, planet.m, G, eps2);
    a_planet = accel_pair(planet.r, star.r,   star.m,   G, eps2);

    // Kick: v(t+dt) = v(t+dt/2) + a(t+dt)*dt/2
    star.v   += a_star   * (0.5 * dt);
    planet.v += a_planet * (0.5 * dt);

    // write back
    bodies[s_idx] = star;
    bodies[p_idx] = planet;
}
