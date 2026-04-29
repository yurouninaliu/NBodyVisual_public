#pragma OPENCL EXTENSION cl_khr_fp64 : enable

typedef struct {
    float4 r;   // position: (x,y,z, unused)
    float4 v;   // velocity: (vx,vy,vz, unused)
    float  m;   // mass
    float  pad; // padding to keep alignment
} Body;

// Compute gravitational acceleration on body i due to body j
inline float4 compute_acceleration(float4 ri, float4 rj, float mj, float G, float eps2)
{
    float4 dr = rj - ri;
    float r2 = dr.x*dr.x + dr.y*dr.y + dr.z*dr.z + eps2;
    float invr = native_rsqrt(r2);
    float invr3 = invr * invr * invr;
    float4 acc = dr * (G * mj * invr3);
    return acc;
}

// Parallelized N-body leapfrog integrator using global memory
__kernel void leapfrog_nbody_global(__global Body* bodies,
                                   __global float4* accelerations,
                                   const int n_bodies,
                                   const float dt,
                                   const float G,
                                   const float eps2)
{
    int i = get_global_id(0);
    
    if (i >= n_bodies) return;
    
    Body body_i = bodies[i];
    
    // Compute total acceleration on body i from all other bodies
    float4 total_accel = (float4)(0.0f, 0.0f, 0.0f, 0.0f);
    
    for (int j = 0; j < n_bodies; j++) {
        if (i != j) {
            Body body_j = bodies[j];
            total_accel += compute_acceleration(body_i.r, body_j.r, body_j.m, G, eps2);
        }
    }
    
    // Store acceleration for the kick steps
    accelerations[i] = total_accel;
    
    // First kick: v(t) -> v(t + dt/2)
    body_i.v += total_accel * (0.5f * dt);
    
    // Drift: r(t) -> r(t + dt)
    body_i.r += body_i.v * dt;
    
    // Write back updated position and intermediate velocity
    bodies[i] = body_i;
}

// Second kernel for final velocity update after all positions are updated
__kernel void leapfrog_nbody_final_kick(__global Body* bodies,
                                       const int n_bodies,
                                       const float dt,
                                       const float G,
                                       const float eps2)
{
    int i = get_global_id(0);
    
    if (i >= n_bodies) return;
    
    Body body_i = bodies[i];
    
    // Recompute acceleration with updated positions
    float4 total_accel = (float4)(0.0f, 0.0f, 0.0f, 0.0f);
    
    for (int j = 0; j < n_bodies; j++) {
        if (i != j) {
            Body body_j = bodies[j];
            total_accel += compute_acceleration(body_i.r, body_j.r, body_j.m, G, eps2);
        }
    }
    
    // Final kick: v(t + dt/2) -> v(t + dt)
    body_i.v += total_accel * (0.5f * dt);
    
    bodies[i] = body_i;
}



