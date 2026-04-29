module opencl_compute;

import std.stdio;
import std.file;
import std.string;
import core.stdc.stddef;

import bindbc.opencl;

void runHelloWorld(string kernelPath = "assets/helloworld.cl",
                         string outPath = "assets/hello_from_opencl.txt")
{
    //platform
    cl_uint numPlatforms = 0;
    clGetPlatformIDs(0, null, &numPlatforms);
    if (numPlatforms == 0) { writeln("No OpenCL platforms."); return; }

    cl_platform_id platform;
    clGetPlatformIDs(1, &platform, null);

    //device
    cl_device_id device;
    cl_int err = clGetDeviceIDs(platform, CL_DEVICE_TYPE_ALL, 1, &device, null);
    if (err != CL_SUCCESS) { writeln("clGetDeviceIDs failed: ", err); return; }

    //context + queue
    cl_context ctx = clCreateContext(null, 1, &device, null, null, &err);
    if (err != CL_SUCCESS) { writeln("clCreateContext failed: ", err); return; }

    cl_command_queue q = clCreateCommandQueue(ctx, device, 0, &err);
    if (err != CL_SUCCESS) { writeln("clCreateCommandQueue failed: ", err); return; }

    //ead kernel source + build
    string src = readText(kernelPath);
    auto csrc = src.toStringz();
    const(char)* sources = csrc;
    size_t lengths = cast(size_t)src.length;

    cl_program prog = clCreateProgramWithSource(ctx, 1, &sources, &lengths, &err);
    if (err != CL_SUCCESS) { writeln("clCreateProgramWithSource failed: ", err); return; }

    err = clBuildProgram(prog, 1, &device, null, null, null);
    if (err != CL_SUCCESS)
    {
        size_t logSize = 0;
        clGetProgramBuildInfo(prog, device, CL_PROGRAM_BUILD_LOG, 0, null, &logSize);
        auto logBuf = new char[logSize];
        clGetProgramBuildInfo(prog, device, CL_PROGRAM_BUILD_LOG, logSize, logBuf.ptr, null);
        writeln("Build failed:\n", logBuf);
        return;
    }

    cl_kernel k = clCreateKernel(prog, "HelloWorld".toStringz(), &err);
    if (err != CL_SUCCESS) { writeln("clCreateKernel failed: ", err); return; }

    //output buffer (14 bytes: "Hello, World!\0")
    enum OUT_N = 14;
    cl_mem outBuf = clCreateBuffer(ctx, CL_MEM_WRITE_ONLY, OUT_N, null, &err);
    if (err != CL_SUCCESS) { writeln("clCreateBuffer failed: ", err); return; }

    err = clSetKernelArg(k, 0, cast(size_t)cl_mem.sizeof, &outBuf);
    if (err != CL_SUCCESS) { writeln("clSetKernelArg failed: ", err); return; }

    //run kernel (1 work-item is enough)
    size_t global = 1;
    err = clEnqueueNDRangeKernel(q, k, 1, null, &global, null, 0, null, null);
    if (err != CL_SUCCESS) { writeln("clEnqueueNDRangeKernel failed: ", err); return; }

    clFinish(q);

    //read back + write file
    char[OUT_N] output;
    err = clEnqueueReadBuffer(q, outBuf, CL_TRUE, 0, OUT_N, output.ptr, 0, null, null);
    if (err != CL_SUCCESS) { writeln("clEnqueueReadBuffer failed: ", err); return; }

    // output contains a C-string; write without the trailing '\0'
    std.file.write(outPath, output[0 .. $-1]);
    writeln(output[0 .. $-1], " written to ", outPath);
}

void runAddOne(int inputValue, string kernelPath = "assets/addone.cl",
                   string outPath = "assets/addone_from_opencl.txt")
{
    // platform
    cl_uint numPlatforms = 0;
    clGetPlatformIDs(0, null, &numPlatforms);
    if (numPlatforms == 0) { writeln("No OpenCL platforms."); return; }

    cl_platform_id platform;
    clGetPlatformIDs(1, &platform, null);

    // device
    cl_device_id device;
    cl_int err = clGetDeviceIDs(platform, CL_DEVICE_TYPE_ALL, 1, &device, null);
    if (err != CL_SUCCESS) { writeln("clGetDeviceIDs failed: ", err); return; }

    // context + queue
    cl_context ctx = clCreateContext(null, 1, &device, null, null, &err);
    if (err != CL_SUCCESS) { writeln("clCreateContext failed: ", err); return; }

    cl_command_queue q = clCreateCommandQueue(ctx, device, 0, &err);
    if (err != CL_SUCCESS) { writeln("clCreateCommandQueue failed: ", err); return; }

    // read kernel source + build
    string src = readText(kernelPath);
    auto csrc = src.toStringz();
    const(char)* sources = csrc;
    size_t lengths = cast(size_t)src.length;

    cl_program prog = clCreateProgramWithSource(ctx, 1, &sources, &lengths, &err);
    if (err != CL_SUCCESS) { writeln("clCreateProgramWithSource failed: ", err); return; }

    err = clBuildProgram(prog, 1, &device, null, null, null);
    if (err != CL_SUCCESS)
    {
        size_t logSize = 0;
        clGetProgramBuildInfo(prog, device, CL_PROGRAM_BUILD_LOG, 0, null, &logSize);
        auto logBuf = new char[logSize];
        clGetProgramBuildInfo(prog, device, CL_PROGRAM_BUILD_LOG, logSize, logBuf.ptr, null);
        writeln("Build failed:\n", logBuf);
        return;
    }

    cl_kernel k = clCreateKernel(prog, "add_one".toStringz(), &err);
    if (err != CL_SUCCESS) { writeln("clCreateKernel failed: ", err); return; }

    // output buffer (1 int)
    cl_mem outBuf = clCreateBuffer(ctx, CL_MEM_WRITE_ONLY, cast(size_t)cl_int.sizeof, null, &err);
    if (err != CL_SUCCESS) { writeln("clCreateBuffer failed: ", err); return; }

    // input value
    cl_int x = inputValue;

    // args: (int x, global int* out)
    err = clSetKernelArg(k, 0, cast(size_t)cl_int.sizeof, &x);
    if (err != CL_SUCCESS) { writeln("clSetKernelArg arg0 failed: ", err); return; }

    err = clSetKernelArg(k, 1, cast(size_t)cl_mem.sizeof, &outBuf);
    if (err != CL_SUCCESS) { writeln("clSetKernelArg arg1 failed: ", err); return; }

    // run kernel (1 work-item)
    size_t global = 1;
    err = clEnqueueNDRangeKernel(q, k, 1, null, &global, null, 0, null, null);
    if (err != CL_SUCCESS) { writeln("clEnqueueNDRangeKernel failed: ", err); return; }

    clFinish(q);

    // read back
    cl_int outputVal = 0;
    err = clEnqueueReadBuffer(q, outBuf, CL_TRUE, 0, cast(size_t)cl_int.sizeof, &outputVal, 0, null, null);
    if (err != CL_SUCCESS) { writeln("clEnqueueReadBuffer failed: ", err); return; }

    // write to file as a string
    auto s = format("%s\n", outputVal);
    std.file.write(outPath, s);
    writeln(s.strip(), " written to ", outPath);
}

align(16) extern(C) struct Float4
{
    float x, y, z, w;
}

align(8) extern(C) struct Float2
{
    float x, y;
}


extern(C) struct BodyCL{
    Float4 r;
    Float4 v;
    Float2 mp; 
}

static assert(Float4.sizeof == 16);
static assert(Float4.alignof == 16);
static assert(Float2.sizeof == 8);
static assert(Float2.alignof == 8);
static assert(BodyCL.alignof >= 8);
static assert(BodyCL.sizeof == 40 || BodyCL.sizeof == 48);

void runLeapfrog2Body(BodyCL starIn,
                      BodyCL planetIn,
                      float dt,
                      float G,
                      float eps2,
                      string kernelPath = "assets/leapfrog_2body.cl",
                      string outPath    = "assets/leapfrog_out.txt"){

    // platform
    cl_uint numPlatforms = 0;
    clGetPlatformIDs(0, null, &numPlatforms);
    if (numPlatforms == 0) { writeln("No OpenCL platforms."); return; }

    cl_platform_id platform;
    clGetPlatformIDs(1, &platform, null);

    // device
    cl_device_id device;
    cl_int err = clGetDeviceIDs(platform, CL_DEVICE_TYPE_ALL, 1, &device, null);
    if (err != CL_SUCCESS) { writeln("clGetDeviceIDs failed: ", err); return; }


    // context + queue
    cl_context ctx = clCreateContext(null, 1, &device, null, null, &err);
    if (err != CL_SUCCESS) { writeln("clCreateContext failed: ", err); return; }

    cl_command_queue q = clCreateCommandQueue(ctx, device, 0, &err);
    if (err != CL_SUCCESS) { writeln("clCreateCommandQueue failed: ", err); return; }

    // read kernel source + build
    string src = readText(kernelPath);
    auto csrc = src.toStringz();
    const(char)* sources = csrc;
    size_t lengths = cast(size_t)src.length;

    cl_program prog = clCreateProgramWithSource(ctx, 1, &sources, &lengths, &err);
    if (err != CL_SUCCESS) { writeln("clCreateProgramWithSource failed: ", err); return; }

    err = clBuildProgram(prog, 1, &device, null, null, null);
    if (err != CL_SUCCESS)
    {
        size_t logSize = 0;
        clGetProgramBuildInfo(prog, device, CL_PROGRAM_BUILD_LOG, 0, null, &logSize);
        auto logBuf = new char[logSize];
        clGetProgramBuildInfo(prog, device, CL_PROGRAM_BUILD_LOG, logSize, logBuf.ptr, null);
        writeln("Build failed:\n", logBuf);
        return;
    }
    // List kernel names in the built program (OpenCL 1.2+ often supports this)
    size_t nameSize = 0;
    cl_int e2 = clGetProgramInfo(prog, CL_PROGRAM_KERNEL_NAMES, 0, null, &nameSize);
    writeln("CL_PROGRAM_KERNEL_NAMES query: err=", e2, " size=", nameSize);

    if (e2 == CL_SUCCESS && nameSize > 1)
    {
        auto names = new char[nameSize];
        clGetProgramInfo(prog, CL_PROGRAM_KERNEL_NAMES, nameSize, names.ptr, null);
        writeln("Kernels in program: ", names);
    }
    else
    {
        // Fallback: enumerate kernels
        cl_uint numKernels = 0;
        e2 = clCreateKernelsInProgram(prog, 0, null, &numKernels);
        writeln("clCreateKernelsInProgram count: err=", e2, " num=", numKernels);

        if (e2 == CL_SUCCESS && numKernels > 0)
        {
            auto kernels = new cl_kernel[numKernels];
            e2 = clCreateKernelsInProgram(prog, numKernels, kernels.ptr, null);
            writeln("clCreateKernelsInProgram list: err=", e2);

            foreach (kk; kernels)
            {
                size_t ks = 0;
                clGetKernelInfo(kk, CL_KERNEL_FUNCTION_NAME, 0, null, &ks);
                auto kn = new char[ks];
                clGetKernelInfo(kk, CL_KERNEL_FUNCTION_NAME, ks, kn.ptr, null);
                writeln("kernel: ", kn);
            }
        }
    }


    // kernel
    cl_kernel k = clCreateKernel(prog, "leapfrog_2body".toStringz(), &err);
    if (err != CL_SUCCESS) { writeln("clCreateKernel failed: ", err); return; }

    // host data: 2 bodies = (star, planet)
    BodyCL[2] bodies;
    bodies[0] = starIn;
    bodies[1] = planetIn;

    // device buffer
    const size_t bodiesBytes = BodyCL.sizeof * bodies.length;
    cl_mem bodiesBuf = clCreateBuffer(ctx,
                                      CL_MEM_READ_WRITE | CL_MEM_COPY_HOST_PTR,
                                      bodiesBytes,
                                      bodies.ptr,
                                      &err);
    if (err != CL_SUCCESS) { writeln("clCreateBuffer bodies failed: ", err); return; }

    // args: (__global Body* bodies, float dt, float G, float eps2)
    err = clSetKernelArg(k, 0, cast(size_t)cl_mem.sizeof, &bodiesBuf);
    if (err != CL_SUCCESS) { writeln("clSetKernelArg arg0 failed: ", err); return; }

    err = clSetKernelArg(k, 1, cast(size_t)float.sizeof, &dt);
    if (err != CL_SUCCESS) { writeln("clSetKernelArg arg1 failed: ", err); return; }

    err = clSetKernelArg(k, 2, cast(size_t)float.sizeof, &G);
    if (err != CL_SUCCESS) { writeln("clSetKernelArg arg2 failed: ", err); return; }

    err = clSetKernelArg(k, 3, cast(size_t)float.sizeof, &eps2);
    if (err != CL_SUCCESS) { writeln("clSetKernelArg arg3 failed: ", err); return; }

    // run kernel: 1 "system" (one star+planet pair) => global size = 1
    size_t global = 1;
    err = clEnqueueNDRangeKernel(q, k, 1, null, &global, null, 0, null, null);
    if (err != CL_SUCCESS) { writeln("clEnqueueNDRangeKernel failed: ", err); return; }

    clFinish(q);

    // read back
    BodyCL[2] outBodies;
    err = clEnqueueReadBuffer(q, bodiesBuf, CL_TRUE, 0, bodiesBytes, outBodies.ptr, 0, null, null);
    if (err != CL_SUCCESS) { writeln("clEnqueueReadBuffer failed: ", err); return; }

    // write to file
    auto s = format(
        "STAR:\n  r = (%.8g, %.8g, %.8g)\n  v = (%.8g, %.8g, %.8g)\n  m = %.8g\nPLANET:\n  r = (%.8g, %.8g, %.8g)\n  v = (%.8g, %.8g, %.8g)\n  m = %.8g\n",
        outBodies[0].r.x, outBodies[0].r.y, outBodies[0].r.z,
        outBodies[0].v.x, outBodies[0].v.y, outBodies[0].v.z,
        outBodies[0].mp.x,
        outBodies[1].r.x, outBodies[1].r.y, outBodies[1].r.z,
        outBodies[1].v.x, outBodies[1].v.y, outBodies[1].v.z,
        outBodies[1].mp.x
    );

    std.file.write(outPath, s);
    writeln("Wrote updated state to ", outPath);
}

void runLeapfrogNBody(BodyCL[] bodiesIn,
                      float dt,
                      float G,
                      float eps2,
                      string kernelName = "leapfrog_nbody_global",
                      string kernelPath = "assets/leapfrog_nbody_parallel.cl",
                      string outPath = "assets/leapfrog_nbody_out.txt")
{
    if (bodiesIn.length == 0) {
        writeln("No bodies provided.");
        return;
    }

    // platform
    cl_uint numPlatforms = 0;
    clGetPlatformIDs(0, null, &numPlatforms);
    if (numPlatforms == 0) { writeln("No OpenCL platforms."); return; }

    cl_platform_id platform;
    clGetPlatformIDs(1, &platform, null);

    // device
    cl_device_id device;
    cl_int err = clGetDeviceIDs(platform, CL_DEVICE_TYPE_ALL, 1, &device, null);
    if (err != CL_SUCCESS) { writeln("clGetDeviceIDs failed: ", err); return; }

    // context + queue
    cl_context ctx = clCreateContext(null, 1, &device, null, null, &err);
    if (err != CL_SUCCESS) { writeln("clCreateContext failed: ", err); return; }

    cl_command_queue q = clCreateCommandQueue(ctx, device, 0, &err);
    if (err != CL_SUCCESS) { writeln("clCreateCommandQueue failed: ", err); return; }

    // read kernel source + build
    string src = readText(kernelPath);
    auto csrc = src.toStringz();
    const(char)* sources = csrc;
    size_t lengths = cast(size_t)src.length;

    cl_program prog = clCreateProgramWithSource(ctx, 1, &sources, &lengths, &err);
    if (err != CL_SUCCESS) { writeln("clCreateProgramWithSource failed: ", err); return; }

    err = clBuildProgram(prog, 1, &device, null, null, null);
    if (err != CL_SUCCESS)
    {
        size_t logSize = 0;
        clGetProgramBuildInfo(prog, device, CL_PROGRAM_BUILD_LOG, 0, null, &logSize);
        auto logBuf = new char[logSize];
        clGetProgramBuildInfo(prog, device, CL_PROGRAM_BUILD_LOG, logSize, logBuf.ptr, null);
        writeln("Build failed:\n", logBuf);
        return;
    }

    // kernel
    cl_kernel k = clCreateKernel(prog, kernelName.toStringz(), &err);
    if (err != CL_SUCCESS) { writeln("clCreateKernel failed: ", err); return; }

    // host data: copy input bodies array
    BodyCL[] bodies = bodiesIn.dup;
    int n_bodies = cast(int)bodies.length;

    // device buffer for bodies
    const size_t bodiesBytes = BodyCL.sizeof * bodies.length;
    cl_mem bodiesBuf = clCreateBuffer(ctx,
                                      CL_MEM_READ_WRITE | CL_MEM_COPY_HOST_PTR,
                                      bodiesBytes,
                                      bodies.ptr,
                                      &err);
    if (err != CL_SUCCESS) { writeln("clCreateBuffer bodies failed: ", err); return; }


    // Two-kernel approach: first kernel for initial kick and drift

    // Create acceleration buffer for the global version
    const size_t accelBytes = Float4.sizeof * bodies.length;
    cl_mem accelBuf = clCreateBuffer(ctx, CL_MEM_READ_WRITE, accelBytes, null, &err);
    if (err != CL_SUCCESS) { writeln("clCreateBuffer accel failed: ", err); return; }

    // Set arguments for first kernel
    err = clSetKernelArg(k, 0, cast(size_t)cl_mem.sizeof, &bodiesBuf);
    if (err != CL_SUCCESS) { writeln("clSetKernelArg arg0 failed: ", err); return; }

    err = clSetKernelArg(k, 1, cast(size_t)cl_mem.sizeof, &accelBuf);
    if (err != CL_SUCCESS) { writeln("clSetKernelArg arg1 failed: ", err); return; }

    err = clSetKernelArg(k, 2, cast(size_t)int.sizeof, &n_bodies);
    if (err != CL_SUCCESS) { writeln("clSetKernelArg arg2 failed: ", err); return; }

    err = clSetKernelArg(k, 3, cast(size_t)float.sizeof, &dt);
    if (err != CL_SUCCESS) { writeln("clSetKernelArg arg3 failed: ", err); return; }

    err = clSetKernelArg(k, 4, cast(size_t)float.sizeof, &G);
    if (err != CL_SUCCESS) { writeln("clSetKernelArg arg4 failed: ", err); return; }

    err = clSetKernelArg(k, 5, cast(size_t)float.sizeof, &eps2);
    if (err != CL_SUCCESS) { writeln("clSetKernelArg arg5 failed: ", err); return; }

    // run first kernel
    size_t global = bodies.length;
    err = clEnqueueNDRangeKernel(q, k, 1, null, &global, null, 0, null, null);
    if (err != CL_SUCCESS) { writeln("clEnqueueNDRangeKernel first failed: ", err); return; }

    clFinish(q);

    // Create second kernel for final kick
    cl_kernel k2 = clCreateKernel(prog, "leapfrog_nbody_final_kick".toStringz(), &err);
    if (err != CL_SUCCESS) { writeln("clCreateKernel second failed: ", err); return; }

    // Set arguments for second kernel
    err = clSetKernelArg(k2, 0, cast(size_t)cl_mem.sizeof, &bodiesBuf);
    if (err != CL_SUCCESS) { writeln("clSetKernelArg 2nd arg0 failed: ", err); return; }

    err = clSetKernelArg(k2, 1, cast(size_t)int.sizeof, &n_bodies);
    if (err != CL_SUCCESS) { writeln("clSetKernelArg 2nd arg1 failed: ", err); return; }

    err = clSetKernelArg(k2, 2, cast(size_t)float.sizeof, &dt);
    if (err != CL_SUCCESS) { writeln("clSetKernelArg 2nd arg2 failed: ", err); return; }

    err = clSetKernelArg(k2, 3, cast(size_t)float.sizeof, &G);
    if (err != CL_SUCCESS) { writeln("clSetKernelArg 2nd arg3 failed: ", err); return; }

    err = clSetKernelArg(k2, 4, cast(size_t)float.sizeof, &eps2);
    if (err != CL_SUCCESS) { writeln("clSetKernelArg 2nd arg4 failed: ", err); return; }

    // run second kernel
    err = clEnqueueNDRangeKernel(q, k2, 1, null, &global, null, 0, null, null);
    if (err != CL_SUCCESS) { writeln("clEnqueueNDRangeKernel second failed: ", err); return; }

    clReleaseKernel(k2);
    clReleaseMemObject(accelBuf);

    

    clFinish(q);

    // read back results
    BodyCL[] outBodies = new BodyCL[bodies.length];
    err = clEnqueueReadBuffer(q, bodiesBuf, CL_TRUE, 0, bodiesBytes, outBodies.ptr, 0, null, null);
    if (err != CL_SUCCESS) { writeln("clEnqueueReadBuffer failed: ", err); return; }

    // write to file in CSV format
    foreach (i, body; outBodies) {
        import std.path : stripExtension;
        string bodyFile = format("%s_body%d.csv", stripExtension(outPath), i);
        string output = "pos_x,pos_y,pos_z,vel_x,vel_y,vel_z,mass\n";
        output ~= format("%.8g,%.8g,%.8g,%.8g,%.8g,%.8g,%.8g\n",
                         body.r.x, body.r.y, body.r.z,
                         body.v.x, body.v.y, body.v.z,
                         body.mp.x);
        std.file.write(bodyFile, output);
    }

    writeln("Wrote ", outBodies.length, " body states to separate CSV files");

    // cleanup
    clReleaseMemObject(bodiesBuf);
    clReleaseKernel(k);
    clReleaseProgram(prog);
    clReleaseCommandQueue(q);
    clReleaseContext(ctx);
}

// Function to append timestep data to existing CSV files
void appendTimestepToFiles(BodyCL[] bodies, float currentTime, string outPath)
{
    import std.path : stripExtension;
    import std.file : exists, append;
    
    foreach (i, body; bodies) {
        string bodyFile = format("%s_body%d.csv", stripExtension(outPath), i);
        string dataRow = format("%.8g,%.8g,%.8g,%.8g,%.8g,%.8g,%.8g,%.8g\n",
                               currentTime,
                               body.r.x, body.r.y, body.r.z,
                               body.v.x, body.v.y, body.v.z,
                               body.mp.x);
        

        if (currentTime <= 0.0f) {
            string header = "t,pos_x,pos_y,pos_z,vel_x,vel_y,vel_z,mass\n";
            std.file.write(bodyFile, header ~ dataRow);
        } else {
            if (!exists(bodyFile)) {
                // Create file with header if it doesn't exist
                string header = "t,pos_x,pos_y,pos_z,vel_x,vel_y,vel_z,mass\n";
                std.file.write(bodyFile, header ~ dataRow);
            } else {
                // Append data to existing file
                append(bodyFile, dataRow);
            }
        }
    }
}

// Modified function that returns updated bodies for time integration
BodyCL[] runLeapfrogNBodyStep(BodyCL[] bodiesIn,
                              float dt,
                              float G,
                              float eps2,
                              string kernelName = "leapfrog_nbody_global",
                              string kernelPath = "assets/leapfrog_nbody_parallel.cl")
{
    if (bodiesIn.length == 0) {
        writeln("No bodies provided.");
        return bodiesIn.dup;
    }

    // platform
    cl_uint numPlatforms = 0;
    clGetPlatformIDs(0, null, &numPlatforms);
    if (numPlatforms == 0) { writeln("No OpenCL platforms."); return bodiesIn.dup; }

    cl_platform_id platform;
    clGetPlatformIDs(1, &platform, null);

    // device
    cl_device_id device;
    cl_int err = clGetDeviceIDs(platform, CL_DEVICE_TYPE_ALL, 1, &device, null);
    if (err != CL_SUCCESS) { writeln("clGetDeviceIDs failed: ", err); return bodiesIn.dup; }

    // context + queue
    cl_context ctx = clCreateContext(null, 1, &device, null, null, &err);
    if (err != CL_SUCCESS) { writeln("clCreateContext failed: ", err); return bodiesIn.dup; }

    cl_command_queue q = clCreateCommandQueue(ctx, device, 0, &err);
    if (err != CL_SUCCESS) { writeln("clCreateCommandQueue failed: ", err); return bodiesIn.dup; }

    // read kernel source + build
    string src = readText(kernelPath);
    auto csrc = src.toStringz();
    const(char)* sources = csrc;
    size_t lengths = cast(size_t)src.length;

    cl_program prog = clCreateProgramWithSource(ctx, 1, &sources, &lengths, &err);
    if (err != CL_SUCCESS) { writeln("clCreateProgramWithSource failed: ", err); return bodiesIn.dup; }

    err = clBuildProgram(prog, 1, &device, null, null, null);
    if (err != CL_SUCCESS)
    {
        size_t logSize = 0;
        clGetProgramBuildInfo(prog, device, CL_PROGRAM_BUILD_LOG, 0, null, &logSize);
        auto logBuf = new char[logSize];
        clGetProgramBuildInfo(prog, device, CL_PROGRAM_BUILD_LOG, logSize, logBuf.ptr, null);
        writeln("Build failed:\n", logBuf);
        return bodiesIn.dup;
    }

    // kernel
    cl_kernel k = clCreateKernel(prog, kernelName.toStringz(), &err);
    if (err != CL_SUCCESS) { writeln("clCreateKernel failed: ", err); return bodiesIn.dup; }

    // host data: copy input bodies array
    BodyCL[] bodies = bodiesIn.dup;
    int n_bodies = cast(int)bodies.length;

    // device buffer for bodies
    const size_t bodiesBytes = BodyCL.sizeof * bodies.length;
    cl_mem bodiesBuf = clCreateBuffer(ctx,
                                      CL_MEM_READ_WRITE | CL_MEM_COPY_HOST_PTR,
                                      bodiesBytes,
                                      bodies.ptr,
                                      &err);
    if (err != CL_SUCCESS) { writeln("clCreateBuffer bodies failed: ", err); return bodiesIn.dup; }


    // Create acceleration buffer
    const size_t accelBytes = Float4.sizeof * bodies.length;
    cl_mem accelBuf = clCreateBuffer(ctx, CL_MEM_READ_WRITE, accelBytes, null, &err);
    if (err != CL_SUCCESS) { writeln("clCreateBuffer accel failed: ", err); return bodiesIn.dup; }

    // Set arguments for first kernel
    err = clSetKernelArg(k, 0, cast(size_t)cl_mem.sizeof, &bodiesBuf);
    if (err != CL_SUCCESS) { writeln("clSetKernelArg arg0 failed: ", err); return bodiesIn.dup; }

    err = clSetKernelArg(k, 1, cast(size_t)cl_mem.sizeof, &accelBuf);
    if (err != CL_SUCCESS) { writeln("clSetKernelArg arg1 failed: ", err); return bodiesIn.dup; }

    err = clSetKernelArg(k, 2, cast(size_t)int.sizeof, &n_bodies);
    if (err != CL_SUCCESS) { writeln("clSetKernelArg arg2 failed: ", err); return bodiesIn.dup; }

    err = clSetKernelArg(k, 3, cast(size_t)float.sizeof, &dt);
    if (err != CL_SUCCESS) { writeln("clSetKernelArg arg3 failed: ", err); return bodiesIn.dup; }

    err = clSetKernelArg(k, 4, cast(size_t)float.sizeof, &G);
    if (err != CL_SUCCESS) { writeln("clSetKernelArg arg4 failed: ", err); return bodiesIn.dup; }

    err = clSetKernelArg(k, 5, cast(size_t)float.sizeof, &eps2);
    if (err != CL_SUCCESS) { writeln("clSetKernelArg arg5 failed: ", err); return bodiesIn.dup; }

    // run first kernel
    size_t global = bodies.length;
    err = clEnqueueNDRangeKernel(q, k, 1, null, &global, null, 0, null, null);
    if (err != CL_SUCCESS) { writeln("clEnqueueNDRangeKernel first failed: ", err); return bodiesIn.dup; }

    clFinish(q);

    // Create second kernel for final kick
    cl_kernel k2 = clCreateKernel(prog, "leapfrog_nbody_final_kick".toStringz(), &err);
    if (err != CL_SUCCESS) { writeln("clCreateKernel second failed: ", err); return bodiesIn.dup; }

    // Set arguments for second kernel
    err = clSetKernelArg(k2, 0, cast(size_t)cl_mem.sizeof, &bodiesBuf);
    if (err != CL_SUCCESS) { writeln("clSetKernelArg 2nd arg0 failed: ", err); return bodiesIn.dup; }

    err = clSetKernelArg(k2, 1, cast(size_t)int.sizeof, &n_bodies);
    if (err != CL_SUCCESS) { writeln("clSetKernelArg 2nd arg1 failed: ", err); return bodiesIn.dup; }

    err = clSetKernelArg(k2, 2, cast(size_t)float.sizeof, &dt);
    if (err != CL_SUCCESS) { writeln("clSetKernelArg 2nd arg2 failed: ", err); return bodiesIn.dup; }

    err = clSetKernelArg(k2, 3, cast(size_t)float.sizeof, &G);
    if (err != CL_SUCCESS) { writeln("clSetKernelArg 2nd arg3 failed: ", err); return bodiesIn.dup; }

    err = clSetKernelArg(k2, 4, cast(size_t)float.sizeof, &eps2);
    if (err != CL_SUCCESS) { writeln("clSetKernelArg 2nd arg4 failed: ", err); return bodiesIn.dup; }

    // run second kernel
    err = clEnqueueNDRangeKernel(q, k2, 1, null, &global, null, 0, null, null);
    if (err != CL_SUCCESS) { writeln("clEnqueueNDRangeKernel second failed: ", err); return bodiesIn.dup; }

    clReleaseKernel(k2);
    clReleaseMemObject(accelBuf);

    

    clFinish(q);

    // read back results
    BodyCL[] outBodies = new BodyCL[bodies.length];
    err = clEnqueueReadBuffer(q, bodiesBuf, CL_TRUE, 0, bodiesBytes, outBodies.ptr, 0, null, null);
    if (err != CL_SUCCESS) { writeln("clEnqueueReadBuffer failed: ", err); return bodiesIn.dup; }

    // cleanup
    clReleaseMemObject(bodiesBuf);
    clReleaseKernel(k);
    clReleaseProgram(prog);
    clReleaseCommandQueue(q);
    clReleaseContext(ctx);
    
    return outBodies;
}