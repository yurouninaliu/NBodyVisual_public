import std.stdio;
import app_support;
import opencl_compute;
import sdl_abstraction;
import opengl_abstraction;
import objgeometry, surface, material, texturematerial, camera, pipeline, uniform, mesh, scene, linear, renderer, instancemesh;
import trail_rendering;
import bindbc.sdl;
import bindbc.opengl;
import std.array;
import std.conv;
import std.file;
import std.string;
import std.algorithm;
import std.random;
import std.math : pow, sin, cos, PI, fabs;




struct GraphicsApp{
    bool mGameIsRunning=true;
    SDL_GLContext mContext;
    SDL_Window* mWindow;

    bool mWireframeMode = false;

    int mScreenWidth = 640;
    int mScreenHeight = 640;

    Renderer mRenderer;
    SceneTree mSceneTree;

    Pipeline mPlanetPipeline;
    ISurface mPlanetSurface;
    string mPlanetTexturePath;
    bool mPlanetResourcesReady = false;
    MeshNode[] mPlanetMeshes;

    Pipeline mTrailPipeline;
    bool mTrailResourcesReady = false;
    TrailNode[] mTrailNodes;
    size_t mTrailMaxPoints = 180;
    size_t mTrailSolidPoints = 16;
    size_t mTrailStride = 2;
    float mTrailPointSize = 4.0f;
    float mPlaybackSpeed = 1.0f;

    Pipeline mInstancePipeline;
    ISurface mRockSurface;
    IMaterial mRockMaterial;
    InstanceMeshNode[] mRockMeshes;
    bool mRockResourcesReady = false;
    bool mRockFieldEnabled = false;
    float mRockInnerAu = 0.0f;
    float mRockOuterAu = 0.0f;
    float mRockInclinationRad = 0.0f;
    float[] mRockInnerAuList;
    float[] mRockOuterAuList;
    float[] mRockInclinationList;
    int[] mRockCountsList;
    float[] mRockSizesList;
    float mRockSpeedMultiplier = 1.0f;
    float mRockBaseRotationSpeed = 0.0015f;

    Camera mCamera;

    /// Setup OpenGL and any libraries
    this(int width, int height){
        mScreenWidth = width;
        mScreenHeight = height;

        // Setup SDL OpenGL Version
        SDL_GL_SetAttribute( SDL_GL_CONTEXT_MAJOR_VERSION, 4 );
        SDL_GL_SetAttribute( SDL_GL_CONTEXT_MINOR_VERSION, 1 );
        SDL_GL_SetAttribute( SDL_GL_CONTEXT_PROFILE_MASK, SDL_GL_CONTEXT_PROFILE_CORE );
        // We want to request a double buffer for smooth updating.
        SDL_GL_SetAttribute(SDL_GL_DOUBLEBUFFER, 1);
        SDL_GL_SetAttribute(SDL_GL_DEPTH_SIZE, 24);

        // Create an application window using OpenGL that supports SDL
        mWindow = SDL_CreateWindow( "dlang - OpenGL",
                SDL_WINDOWPOS_UNDEFINED,
                SDL_WINDOWPOS_UNDEFINED,
                mScreenWidth,
                mScreenHeight,
                SDL_WINDOW_OPENGL | SDL_WINDOW_SHOWN );

        // Create the OpenGL context and associate it with our window
        mContext = SDL_GL_CreateContext(mWindow);

        // Load OpenGL Function calls
        auto retVal = LoadOpenGLLib();

        // Check OpenGL version
        GetOpenGLVersionInfo();

    mCamera = new Camera(mScreenWidth, mScreenHeight);

        mRenderer = new Renderer(mWindow,mScreenWidth,mScreenHeight);

        mSceneTree = new SceneTree("root");
    }

    ~this(){
        // Destroy our context
        SDL_GL_DeleteContext(mContext);
        // Destroy our window
        SDL_DestroyWindow(mWindow);
    }

    /// Handle input
    void Input(){
        // Store an SDL Event
        SDL_Event event;
        while(SDL_PollEvent(&event)){
            if(event.type == SDL_QUIT){
                writeln("Exit event triggered (probably clicked 'x' at top of the window)");
                mGameIsRunning= false;
            }
            if(event.type == SDL_KEYDOWN){
                const float rotationStep = 0.03f;
                if(event.key.keysym.scancode == SDL_SCANCODE_ESCAPE){
                    writeln("Pressed escape key and now exiting...");
                    mGameIsRunning= false;
                }
                else if (event.key.keysym.scancode == SDL_SCANCODE_TAB){
                    if (mWireframeMode){
                        mWireframeMode = false;
                        glPolygonMode(GL_FRONT_AND_BACK, GL_FILL);
                    }
                    else{
                        mWireframeMode = true;
                        glPolygonMode(GL_FRONT_AND_BACK, GL_LINE);
                    }
                }
                else if(event.key.keysym.sym == SDLK_s){
                        mCamera.MoveBackward();
                        mCamera.UpdateViewMatrix();
                }
                else if(event.key.keysym.sym == SDLK_w){
                        mCamera.MoveForward();
                        mCamera.UpdateViewMatrix();
                }
                else if(event.key.keysym.sym == SDLK_a){
                        mCamera.MoveLeft();
                        mCamera.UpdateViewMatrix();
                }
                else if(event.key.keysym.sym == SDLK_d){
                        mCamera.MoveRight();
                        mCamera.UpdateViewMatrix();
                }
                else if(event.key.keysym.sym == SDLK_q){
                        mCamera.MoveUp();
                        mCamera.UpdateViewMatrix();
                }
                else if(event.key.keysym.sym == SDLK_e){
                        mCamera.MoveDown();
                        mCamera.UpdateViewMatrix();
                }
        else if(event.key.keysym.scancode == SDL_SCANCODE_LEFT){
            mCamera.RotateYawPitch(rotationStep, 0.0f);
        }
        else if(event.key.keysym.scancode == SDL_SCANCODE_RIGHT){
            mCamera.RotateYawPitch(-rotationStep, 0.0f);
        }
        else if(event.key.keysym.scancode == SDL_SCANCODE_UP){
            mCamera.RotateYawPitch(0.0f, rotationStep);
        }
        else if(event.key.keysym.scancode == SDL_SCANCODE_DOWN){
            mCamera.RotateYawPitch(0.0f, -rotationStep);
        }
                else if(event.key.keysym.scancode == SDL_SCANCODE_SPACE){
                    writeln("Pressed space key ");
                }
                else{
                    writeln("Pressed a key ");
                }
            }
        }
        // const Uint8* keystate = SDL_GetKeyboardState(null);

        // if (keystate[SDL_SCANCODE_W]) {
        //     mCamera.MoveForward();
        // }
        // if (keystate[SDL_SCANCODE_S]) {
        //     mCamera.MoveBackward();
        // }
    }



    private MeshNode createPlanetMesh(size_t index) {
        // Default to Mars mesh
        ISurface mObj = new SurfaceObj("./assets/mars/mars.obj");
        (cast(SurfaceObj)mObj).LoadObjFile();
        (cast(SurfaceObj)mObj).SetUp();
        return createPlanetMesh(index, mObj, "./assets/mars/mars.mtl");
    }

    private MeshNode createPlanetMesh(size_t index, ISurface surface, string mtlPath) {
        if (!mPlanetResourcesReady) {
            return null;
        }
        string name = "planet" ~ to!string(index);
        IMaterial planetMaterial = new TextureMaterial(mPlanetPipeline.mPipelineName, mtlPath);
        planetMaterial.AddUniform(new Uniform("sampler1", 0));
        planetMaterial.AddUniform(new Uniform("uModel", "mat4", null));
        planetMaterial.AddUniform(new Uniform("uView", "mat4", mCamera.mViewMatrix.DataPtr()));
        planetMaterial.AddUniform(new Uniform("uProjection", "mat4", mCamera.mProjectionMatrix.DataPtr()));
        MeshNode mesh = new MeshNode(name, surface, planetMaterial);
        mSceneTree.GetRootNode().AddChildSceneNode(mesh);
        if (mPlanetMeshes.length < index) {
            mPlanetMeshes.length = index;
        }
        mPlanetMeshes[index - 1] = mesh;
        return mesh;
    }

    private MeshNode ensurePlanetMesh(size_t index) {
        if (index == 0) {
            return null;
        }
        if (mPlanetMeshes.length >= index && mPlanetMeshes[index - 1] !is null) {
            return mPlanetMeshes[index - 1];
        }
        return createPlanetMesh(index);
    }

    private TrailNode createTrailNode(size_t index) {
        if (!mTrailResourcesReady) {
            return null;
        }
        string name = "trail" ~ to!string(index);
        TrailSurface surface = new TrailSurface(mTrailMaxPoints);
        surface.SetUp();
        vec3 trailColor = vec3(1.0f, 1.0f, 1.0f);
        IMaterial trailMaterial = new IMaterial(mTrailPipeline.mPipelineName);
        TrailNode node = new TrailNode(name, surface, trailMaterial, trailColor, mTrailPointSize);
        trailMaterial.AddUniform(new Uniform("uView", "mat4", mCamera.mViewMatrix.DataPtr()));
        trailMaterial.AddUniform(new Uniform("uProjection", "mat4", mCamera.mProjectionMatrix.DataPtr()));
        trailMaterial.AddUniform(new Uniform("uColor", "vec3", node.mColor.DataPtr()));
        trailMaterial.AddUniform(new Uniform("uPointSize", mTrailPointSize));
        mSceneTree.GetRootNode().AddChildSceneNode(node);
        if (mTrailNodes.length < index) {
            mTrailNodes.length = index;
        }
        mTrailNodes[index - 1] = node;
        return node;
    }

    private TrailNode ensureTrailNode(size_t index) {
        if (index == 0) {
            return null;
        }
        if (mTrailNodes.length >= index && mTrailNodes[index - 1] !is null) {
            return mTrailNodes[index - 1];
        }
        return createTrailNode(index);
    }

    void SetupScene(SimulationSettings settings = null){
        string sunmesh = "./assets/sun/sun.obj";
        string suntexture = "./assets/sun/sun.mtl";
        string rockmesh = "./assets/rock/rock.obj";
        string rocktexture = "./assets/rock/rock.mtl";

        Pipeline texturePipeline = new Pipeline("TexturePipeline","./pipelines/texture/basic.vert","./pipelines/texture/basic.frag");
        mInstancePipeline = new Pipeline("InstancePipeline","./pipelines/instance/basic.vert","./pipelines/instance/basic.frag");
        mTrailPipeline = new Pipeline("TrailPipeline", "./pipelines/trail/basic.vert", "./pipelines/trail/basic.frag");
        mTrailResourcesReady = true;

        string[] planetNames = [
            "Mercury", "Venus", "Earth", "Mars",
            "Jupiter", "Saturn", "Uranus", "Neptune"
        ];
        string[] meshPaths = [
            "./assets/mercury/mercury.obj",
            "./assets/venus/venus.obj",
            "./assets/earth/earth.obj",
            "./assets/mars/mars.obj",
            "./assets/jupiter/jupiter.obj",
            "./assets/saturn/saturn.obj",
            "./assets/uranus/uranus.obj",
            "./assets/neptune/neptune.obj"
        ];
        string[] mtlPaths = [
            "./assets/mercury/mercury.mtl",
            "./assets/venus/venus.mtl",
            "./assets/earth/earth.mtl",
            "./assets/mars/mars.mtl",
            "./assets/jupiter/jupiter.mtl",
            "./assets/saturn/saturn.mtl",
            "./assets/uranus/uranus.mtl",
            "./assets/neptune/neptune.mtl"
        ];

        size_t numPlanets = 2;
        if (settings !is null && settings.planetTextures.length > 0)
            numPlanets = settings.planetTextures.length;

        mPlanetPipeline = texturePipeline;
        mPlanetMeshes.length = numPlanets;
        mPlanetResourcesReady = true;

        for (size_t i = 0; i < numPlanets; ++i) {
            string tex = (i == 0) ? "Earth" : "Mars";
            if (settings !is null && i < settings.planetTextures.length)
                tex = settings.planetTextures[i];
            size_t texIdx = 3; // Default to Mars
            foreach (idx, pname; planetNames) {
                if (tex == pname) {
                    texIdx = idx;
                    break;
                }
            }
            if (texIdx >= meshPaths.length) texIdx = 3;
            ISurface mObj = new SurfaceObj(meshPaths[texIdx]);
            (cast(SurfaceObj)mObj).LoadObjFile();
            (cast(SurfaceObj)mObj).SetUp();
            IMaterial planetMaterial = new TextureMaterial(mPlanetPipeline.mPipelineName, mtlPaths[texIdx]);
            planetMaterial.AddUniform(new Uniform("sampler1", 0));
            planetMaterial.AddUniform(new Uniform("uModel", "mat4", null));
            planetMaterial.AddUniform(new Uniform("uView", "mat4", mCamera.mViewMatrix.DataPtr()));
            planetMaterial.AddUniform(new Uniform("uProjection", "mat4", mCamera.mProjectionMatrix.DataPtr()));
            MeshNode mesh = new MeshNode("planet" ~ to!string(i + 1), mObj, planetMaterial);
            mSceneTree.GetRootNode().AddChildSceneNode(mesh);
            mPlanetMeshes[i] = mesh;
        }

        ISurface mSun = new SurfaceObj(sunmesh);
        (cast(SurfaceObj)mSun).LoadObjFile();
        (cast(SurfaceObj)mSun).SetUp();
        IMaterial mSunMaterial = new TextureMaterial(texturePipeline.mPipelineName, suntexture);
        mSunMaterial.AddUniform(new Uniform("sampler1", 0));
        mSunMaterial.AddUniform(new Uniform("uModel", "mat4", null));
        mSunMaterial.AddUniform(new Uniform("uView", "mat4", mCamera.mViewMatrix.DataPtr()));
        mSunMaterial.AddUniform(new Uniform("uProjection", "mat4", mCamera.mProjectionMatrix.DataPtr()));
        MeshNode mSunMesh = new MeshNode("sun",mSun,mSunMaterial);
        mSceneTree.GetRootNode().AddChildSceneNode(mSunMesh);

        mRockSurface = new SurfaceObj(rockmesh);
        (cast(SurfaceObj)mRockSurface).LoadObjFile();
        (cast(SurfaceObj)mRockSurface).SetUp();
        mRockMaterial = new TextureMaterial(mInstancePipeline.mPipelineName, rocktexture);
        mRockMaterial.AddUniform(new Uniform("sampler1", 0));
        mRockMaterial.AddUniform(new Uniform("uView", "mat4", mCamera.mViewMatrix.DataPtr()));
        mRockMaterial.AddUniform(new Uniform("uProjection", "mat4", mCamera.mProjectionMatrix.DataPtr()));
        mRockResourcesReady = true;
    }

    void SetPlaybackSpeed(float speedMultiplier){
        if (speedMultiplier < 0.1f) {
            mPlaybackSpeed = 0.1f;
        } else {
            mPlaybackSpeed = speedMultiplier;
        }
    }

    mat4[] createRockField(float innerAu, float outerAu, float inclinationRad, int numRocks, float size){
        mat4[] rockField;
        float minAu = innerAu;
        float maxAu = outerAu;
        if (maxAu < minAu) {
            float temp = minAu;
            minAu = maxAu;
            maxAu = temp;
        }
        float auScale = 1.495978707e11f / 1e10f;
        float minRadius = minAu * auScale;
        float maxRadius = maxAu * auScale;

        float cosI = cos(inclinationRad);
        float sinI = sin(inclinationRad);
        vec3 normal = vec3(0.0f, sinI, cosI);
        vec3 basisU = Normalize(Cross(vec3(1.0f, 0.0f, 0.0f), normal));
        vec3 basisV = Cross(normal, basisU);
        for (int i = 0; i < numRocks; i++){
            mat4 rockTransform;

            float rotation = std.random.uniform(0.0f, 2.0f * PI);

            float phase = std.random.uniform(0.0f, 2.0f * PI);
            float radius = std.random.uniform(minRadius, maxRadius);
            float radialJitter = std.random.uniform(-0.15f, 0.15f);
            float adjustedRadius = radius + radialJitter;
            if (adjustedRadius < minRadius) {
                adjustedRadius = minRadius;
            } else if (adjustedRadius > maxRadius) {
                adjustedRadius = maxRadius;
            }
            float thickness = std.random.uniform(-0.03f, 0.03f);
            vec3 position = basisU * (adjustedRadius * cos(phase)) +
                            basisV * (adjustedRadius * sin(phase)) +
                            normal * thickness;
            rockTransform = MatrixMakeTranslation(position);
            rockTransform = rockTransform * MatrixMakeYRotation(rotation);

            float minScale = size * 0.8f;
            float maxScale = size * 1.2f;
            float scale = std.random.uniform(minScale, maxScale);
            rockTransform = rockTransform * MatrixMakeScale(vec3(scale, scale, scale));

            rockField ~= rockTransform;
        }
        return rockField;
    }

    void UpdateRockFields(float[] innerAu, float[] outerAu, float[] inclinationDeg, int[] counts, float[] sizes, float playbackSpeed){
        if (!mRockResourcesReady) {
            return;
        }

        if (innerAu.length == 0 || outerAu.length == 0 || inclinationDeg.length == 0) {
            foreach (mesh; mRockMeshes) {
                if (mesh !is null) {
                    mesh.SetInstanceMatrices([]);
                }
            }
            mRockFieldEnabled = false;
            mRockInnerAuList.length = 0;
            mRockOuterAuList.length = 0;
            mRockInclinationList.length = 0;
            mRockCountsList.length = 0;
            mRockSizesList.length = 0;
            return;
        }

    bool settingsChanged = innerAu.length != mRockInnerAuList.length ||
                               outerAu.length != mRockOuterAuList.length ||
                               inclinationDeg.length != mRockInclinationList.length ||
                               counts.length != mRockCountsList.length ||
                               sizes.length != mRockSizesList.length;
    bool speedChanged = fabs(playbackSpeed - mRockSpeedMultiplier) > 0.0001f;
        if (!settingsChanged) {
            foreach (i; 0 .. innerAu.length) {
                if (fabs(innerAu[i] - mRockInnerAuList[i]) > 0.0001f ||
                    fabs(outerAu[i] - mRockOuterAuList[i]) > 0.0001f ||
                    fabs(inclinationDeg[i] - mRockInclinationList[i]) > 0.0001f ||
                    (i < counts.length && i < mRockCountsList.length && counts[i] != mRockCountsList[i]) ||
                    (i < sizes.length && i < mRockSizesList.length && fabs(sizes[i] - mRockSizesList[i]) > 0.0001f)) {
                    settingsChanged = true;
                    break;
                }
            }
        }
        if (!settingsChanged) {
            if (speedChanged) {
                mRockSpeedMultiplier = playbackSpeed;
                foreach (mesh; mRockMeshes) {
                    if (mesh !is null) {
                        mesh.SetRotationSpeed(mRockBaseRotationSpeed * mRockSpeedMultiplier);
                    }
                }
            }
            return;
        }

        mRockInnerAuList = innerAu.dup;
        mRockOuterAuList = outerAu.dup;
        mRockInclinationList = inclinationDeg.dup;
    mRockCountsList = counts.dup;
    mRockSizesList = sizes.dup;
    mRockSpeedMultiplier = playbackSpeed;

        auto count = innerAu.length;
        if (mRockMeshes.length < count) {
            mRockMeshes.length = count;
        }

        for (size_t i = 0; i < count; i++) {
            float minAu = innerAu[i];
            float maxAu = i < outerAu.length ? outerAu[i] : innerAu[i];
            float incDeg = i < inclinationDeg.length ? inclinationDeg[i] : 0.0f;
            int fieldCount = i < counts.length ? counts[i] : 300;
            float size = i < sizes.length ? sizes[i] : 0.06f;
            if (minAu <= 0.0f || maxAu <= 0.0f) {
                continue;
            }
            if (fieldCount < 1) {
                fieldCount = 1;
            }
            if (size <= 0.0f) {
                size = 0.06f;
            }
            if (maxAu < minAu) {
                float temp = minAu;
                minAu = maxAu;
                maxAu = temp;
            }
            float incRad = incDeg * PI / 180.0f;
            mat4[] rockField = createRockField(minAu, maxAu, incRad, fieldCount, size);
            vec3 beltNormal = vec3(0.0f, sin(incRad), cos(incRad));
            if (mRockMeshes[i] is null) {
                mRockMeshes[i] = new InstanceMeshNode(
                    "rock_field_" ~ to!string(i + 1),
                    mRockSurface,
                    mRockMaterial,
                    rockField,
                    true,
                    beltNormal,
                    mRockBaseRotationSpeed * mRockSpeedMultiplier
                );
                mSceneTree.GetRootNode().AddChildSceneNode(mRockMeshes[i]);
            } else {
                mRockMeshes[i].SetInstanceMatrices(rockField);
                mRockMeshes[i].SetRotationAxis(beltNormal);
                mRockMeshes[i].SetRotationSpeed(mRockBaseRotationSpeed * mRockSpeedMultiplier);
            }
        }

        mRockFieldEnabled = true;
        if (mRockMeshes.length > count) {
            foreach (i; count .. mRockMeshes.length) {
                if (mRockMeshes[i] !is null) {
                    mRockMeshes[i].SetInstanceMatrices([]);
                }
            }
        }
    }

    /// Update gamestate
    void Update(SimulationSettings settings = null){
        static float planetSelfSpin = 0.0f;   planetSelfSpin += 0.01f;
        const double earthMassKg = 5.972e24;
        const double jupiterMassKg = 1.898e27;
        const double solarMassKg = 1.989e30;
        static string[][] planetPositions;
        static int currentLine = 0;
        static bool dataLoaded = false;
        static float playbackAccumulator = 0.0f;
        static size_t[] bodyFileSizes;
        static vec3[][] sharedTrailHistory;
        static float lastSharedTime = -1.0f;

        // Update rock fields
        if (settings !is null) {
            float[] rockInnerAu;
            float[] rockOuterAu;
            float[] rockInclinationDeg;
            int[] rockCounts;
            float[] rockSizes;
            float rockSpeedMultiplier = 1.0f;
            bool paused = false;
            synchronized (settings) {
                rockInnerAu = settings.rockInnerAu.dup;
                rockOuterAu = settings.rockOuterAu.dup;
                rockInclinationDeg = settings.rockInclinationDeg.dup;
                rockCounts = settings.rockCounts.dup;
                rockSizes = settings.rockSizes.dup;
                rockSpeedMultiplier = settings.speedMultiplier;
                paused = settings.paused;
            }
            float effectiveRockSpeed = paused ? 0.0f : rockSpeedMultiplier;
            UpdateRockFields(rockInnerAu, rockOuterAu, rockInclinationDeg, rockCounts, rockSizes, effectiveRockSpeed);
        }
        // If the integrator published a shared latestBodies buffer in settings,
        // read that first. Otherwise fall back to CSV.
        BodyCL[] sharedBodies;
        float sharedTime = 0.0f;
        if (settings !is null) {
            synchronized (settings) {
                if (settings.latestBodies.length > 0) {
                    sharedBodies = settings.latestBodies.dup;
                }
                sharedTime = settings.latestTime;
            }
        }

    bool usedSharedBodies = sharedBodies.length > 0;
    if (usedSharedBodies) {
            double scaleDown = 1e10;
            auto planetCount = mPlanetMeshes.length;
            if (sharedTrailHistory.length < planetCount) {
                sharedTrailHistory.length = planetCount;
            }
            // Clear trail history if a new run just started, time reset, or body count changed
            if ((sharedTime <= 0.0f && lastSharedTime > 0.0f) ||
                (sharedTime < lastSharedTime) ||
                sharedBodies.length < (planetCount + 1)) {
                foreach (i; 0 .. sharedTrailHistory.length) {
                    sharedTrailHistory[i].length = 0;
                }
            }
            lastSharedTime = sharedTime;

            // Update sun from body[0]
            if (sharedBodies.length > 0) {
                auto sunBody = sharedBodies[0];
                MeshNode msunMesh = cast(MeshNode)mSceneTree.FindNode("sun");
                if (msunMesh !is null) {
                    double pos_x = sunBody.r.x / scaleDown;
                    double pos_y = sunBody.r.y / scaleDown;
                    double pos_z = sunBody.r.z / scaleDown;
                    msunMesh.mModelMatrix = MatrixMakeTranslation(vec3(cast(float)pos_x, cast(float)pos_y, cast(float)pos_z));
                    msunMesh.mModelMatrix = msunMesh.mModelMatrix * MatrixMakeYRotation(planetSelfSpin);
                    msunMesh.mModelMatrix = msunMesh.mModelMatrix * MatrixMakeScale(vec3(2.0f, 2.0f, 2.0f));
                }
            }

            // Update planet meshes (start at body index 1)
            foreach (i; 0 .. planetCount) {
                auto bodyIndex = i + 1;
                if (bodyIndex >= sharedBodies.length) break;
                MeshNode mesh = ensurePlanetMesh(i + 1);
                if (mesh is null) continue;
                auto body = sharedBodies[bodyIndex];
                try {
                    double massKg = body.mp.x > 0.0f ? body.mp.x : 5.972e24;
                    if (massKg <= 0.0) {
                        mesh.mModelMatrix = MatrixMakeScale(vec3(0.0f, 0.0f, 0.0f));
                        mesh.mOrbit = mesh.mModelMatrix;
                    } else {
                        double scale = pow(massKg / 5.972e24, 0.28f);
                        double pos_x = body.r.x / scaleDown;
                        double pos_y = body.r.y / scaleDown;
                        double pos_z = body.r.z / scaleDown;
                        mesh.mModelMatrix = MatrixMakeTranslation(vec3(cast(float)pos_x, cast(float)pos_y, cast(float)pos_z));
                        mesh.mOrbit = mesh.mModelMatrix;
                        mesh.mModelMatrix = mesh.mModelMatrix * MatrixMakeYRotation(planetSelfSpin);
                        mesh.mModelMatrix = mesh.mModelMatrix * MatrixMakeScale(vec3(cast(float)scale, cast(float)scale, cast(float)scale));
                    }
                } catch (Exception e) {
                    writeln("Error applying shared body state: ", e.msg);
                }

                // Append to trail history for this planet
                float px = cast(float)(body.r.x / 1e10);
                float py = cast(float)(body.r.y / 1e10);
                float pz = cast(float)(body.r.z / 1e10);
                sharedTrailHistory[i] ~= vec3(px, py, pz);
                size_t maxHistory = mTrailMaxPoints * mTrailStride;
                if (maxHistory < mTrailMaxPoints) {
                    maxHistory = mTrailMaxPoints;
                }
                if (sharedTrailHistory[i].length > maxHistory) {
                    sharedTrailHistory[i] = sharedTrailHistory[i][$ - maxHistory .. $];
                }
            }

            // Update trails using shared bodies for planets
            foreach (i; 0 .. planetCount) {
                auto bodyIndex = i + 1;
                if (bodyIndex >= sharedBodies.length) break;
                TrailNode trailNode = ensureTrailNode(i + 1);
                if (trailNode is null) continue;
                float[] trailVertices;
                size_t pointsAdded = 0;
                auto history = sharedTrailHistory[i];
                if (history.length > 0) {
                    int lineIndex = cast(int)(history.length - 1);
                    while (lineIndex >= 0 && pointsAdded < mTrailMaxPoints) {
                        auto pos = history[lineIndex];
                        float alpha = 1.0f;
                        if (pointsAdded >= mTrailSolidPoints) {
                            float fadeSpan = cast(float)(mTrailMaxPoints - mTrailSolidPoints);
                            if (fadeSpan > 1.0f) {
                                float t = cast(float)(pointsAdded - mTrailSolidPoints) / (fadeSpan - 1.0f);
                                alpha = 1.0f - t;
                                if (alpha < 0.0f) alpha = 0.0f;
                            }
                        }

                        trailVertices ~= pos.x;
                        trailVertices ~= pos.y;
                        trailVertices ~= pos.z;
                        trailVertices ~= alpha;
                        pointsAdded++;
                        lineIndex -= cast(int)mTrailStride;
                    }
                }
                trailNode.UpdatePoints(trailVertices, pointsAdded);
            }

            if (mRockMeshes.length > 0 && settings !is null) {
                float[] rockSizes;
                int[] rockCounts;
                synchronized (settings) {
                    rockSizes = settings.rockSizes.dup;
                    rockCounts = settings.rockCounts.dup;
                }

                size_t rockStart = planetCount + 1;
                size_t bodyIndex = rockStart;
                foreach (fieldIndex; 0 .. mRockMeshes.length) {
                    auto mesh = mRockMeshes[fieldIndex];
                    if (mesh is null) continue;
                    int fieldCount = (fieldIndex < rockCounts.length) ? rockCounts[fieldIndex] : 0;
                    if (fieldCount <= 0) {
                        mesh.SetInstanceMatrices([]);
                        continue;
                    }
                    float size = (fieldIndex < rockSizes.length && rockSizes[fieldIndex] > 0.0f)
                        ? rockSizes[fieldIndex]
                        : 0.06f;

                    mat4[] instanceMatrices;
                    for (int r = 0; r < fieldCount; ++r) {
                        if (bodyIndex >= sharedBodies.length) break;
                        auto body = sharedBodies[bodyIndex];
                        float px = cast(float)(body.r.x / 1e10);
                        float py = cast(float)(body.r.y / 1e10);
                        float pz = cast(float)(body.r.z / 1e10);
                        mat4 rockTransform = MatrixMakeTranslation(vec3(px, py, pz));
                        rockTransform = rockTransform * MatrixMakeScale(vec3(size, size, size));
                        instanceMatrices ~= rockTransform;
                        bodyIndex++;
                    }
                    mesh.SetInstanceMatrices(instanceMatrices);
                    mesh.SetRotationSpeed(0.0f);
                }
            }
        } else {
            // Fallback to CSV streaming
            size_t numBodies = 0;
            for (size_t i = 1; ; i++) {
                string bodyFile = format("./assets/solar_system_year_body_body%d.csv", i);
                if (!exists(bodyFile)) {
                    break;
                }
                numBodies = i;
            }

            if (planetPositions.length < numBodies) {
                planetPositions.length = numBodies;
                bodyFileSizes.length = numBodies;
            }

            foreach (i; 0 .. numBodies) {
                string bodyFile = format("./assets/solar_system_year_body_body%d.csv", i + 1);
                auto size = getSize(bodyFile);
                if (size != bodyFileSizes[i]) {
                    try {
                        string csv = readText(bodyFile);
                        planetPositions[i] = csv.split('\n');
                        bodyFileSizes[i] = size;
                    } catch (Exception e) {
                        writeln("Error loading CSV file for body", i + 1, ": ", e.msg);
                    }
                }
            }

            dataLoaded = false;
            foreach (positions; planetPositions[0 .. numBodies]) {
                if (positions.length > 1) {
                    dataLoaded = true;
                    break;
                }
            }

            size_t maxLines = 0;
            foreach (positions; planetPositions[0 .. numBodies]) {
                if (positions.length > maxLines) {
                    maxLines = positions.length;
                }
            }

            if (dataLoaded && maxLines > 1) {
            playbackAccumulator += mPlaybackSpeed;
            int step = cast(int)playbackAccumulator;
            if (step > 0) {
                playbackAccumulator -= cast(float)step;
                if (currentLine < cast(int)(maxLines - 1)) {
                    currentLine += step;
                }
            }

            foreach (i; 0 .. numBodies) {
                auto positions = planetPositions[i];
                if (positions.length <= 1 || currentLine >= positions.length) {
                    continue;
                }
                MeshNode mesh = ensurePlanetMesh(i + 1);
                if (mesh is null) {
                    continue;
                }
                string line = positions[currentLine];
                if (line.length == 0) {
                    continue;
                }
                string[] parts = line.split(',');
                if (parts.length < 4) {
                    continue;
                }
                try {
                    double massKg = parts.length >= 8 ? to!double(parts[7]) : earthMassKg;
                    if (massKg <= 0.0) {
                        mesh.mModelMatrix = MatrixMakeScale(vec3(0.0f, 0.0f, 0.0f));
                        mesh.mOrbit = mesh.mModelMatrix;
                    } else {
                        double scale = pow(massKg / earthMassKg, 0.28f);
                        double pos_x = to!double(parts[1]) / 1e10;
                        double pos_y = to!double(parts[2]) / 1e10;
                        double pos_z = to!double(parts[3]) / 1e10;
                        mesh.mModelMatrix = MatrixMakeTranslation(vec3(cast(float)pos_x, cast(float)pos_y, cast(float)pos_z));
                        mesh.mOrbit = mesh.mModelMatrix;
                        mesh.mModelMatrix = mesh.mModelMatrix * MatrixMakeYRotation(planetSelfSpin);
                        mesh.mModelMatrix = mesh.mModelMatrix * MatrixMakeScale(vec3(cast(float)scale, cast(float)scale, cast(float)scale));
                    }
                } catch (Exception e) {
                    writeln("Error parsing CSV line for body", i + 1, ": ", e.msg);
                }
            }

            foreach (i; 0 .. numBodies) {
                auto positions = planetPositions[i];
                TrailNode trailNode = ensureTrailNode(i + 1);
                if (trailNode is null) {
                    continue;
                }
                float[] trailVertices;
                size_t pointsAdded = 0;
                if (positions.length > 1 && currentLine < positions.length) {
                    int lineIndex = currentLine;
                    while (lineIndex >= 0 && pointsAdded < mTrailMaxPoints) {
                        if (lineIndex < positions.length) {
                            string trailLine = positions[lineIndex];
                            if (trailLine.length > 0) {
                                string[] parts = trailLine.split(',');
                                if (parts.length >= 4) {
                                    try {
                                        double massKg = parts.length >= 8 ? to!double(parts[7]) : earthMassKg;
                                        if (massKg > 0.0) {
                                            double pos_x = to!double(parts[1]) / 1e10;
                                            double pos_y = to!double(parts[2]) / 1e10;
                                            double pos_z = to!double(parts[3]) / 1e10;

                                            float alpha = 1.0f;
                                            if (pointsAdded >= mTrailSolidPoints) {
                                                float fadeSpan = cast(float)(mTrailMaxPoints - mTrailSolidPoints);
                                                if (fadeSpan > 1.0f) {
                                                    float t = cast(float)(pointsAdded - mTrailSolidPoints) / (fadeSpan - 1.0f);
                                                    alpha = 1.0f - t;
                                                    if (alpha < 0.0f) {
                                                        alpha = 0.0f;
                                                    }
                                                }
                                            }

                                            trailVertices ~= cast(float)pos_x;
                                            trailVertices ~= cast(float)pos_y;
                                            trailVertices ~= cast(float)pos_z;
                                            trailVertices ~= alpha;
                                            pointsAdded++;
                                        }
                                    } catch (Exception e) {
                                    }
                                }
                            }
                        }
                        lineIndex -= cast(int)mTrailStride;
                    }
                }
                trailNode.UpdatePoints(trailVertices, pointsAdded);
            }

            if (mPlanetMeshes.length > numBodies) {
                foreach (i; numBodies .. mPlanetMeshes.length) {
                    MeshNode extraMesh = mPlanetMeshes[i];
                    if (extraMesh !is null) {
                        extraMesh.mModelMatrix = MatrixMakeScale(vec3(0.0f, 0.0f, 0.0f));
                        extraMesh.mOrbit = extraMesh.mModelMatrix;
                    }
                }
            }

            if (mTrailNodes.length > numBodies) {
                foreach (i; numBodies .. mTrailNodes.length) {
                    TrailNode extraTrail = mTrailNodes[i];
                    if (extraTrail !is null) {
                        extraTrail.UpdatePoints([], 0);
                    }
                }
            }

            if (currentLine >= maxLines && maxLines > 0) {
                currentLine = cast(int)(maxLines - 1);
            }
            }
        }


        if (!usedSharedBodies) {
            static float sunyRotation = 0.0f;   sunyRotation += 0.01f;
            MeshNode msunMesh = cast(MeshNode)mSceneTree.FindNode("sun");
            msunMesh.mModelMatrix = MatrixMakeTranslation(vec3(0.0f,0.0f,0.0f));
            msunMesh.mModelMatrix = msunMesh.mModelMatrix * MatrixMakeYRotation(sunyRotation);
            msunMesh.mModelMatrix = msunMesh.mModelMatrix * MatrixMakeScale(vec3(2.0f,2.0f,2.0f));
        }

    }

    void Render(){
        // Clear the renderer each time we render
        // glViewport(0,0,mScreenWidth,mScreenHeight);
        // glClearColor(0.0f,0.6f,0.8f,1.0f);
        // glClear(GL_COLOR_BUFFER_BIT);
        // glEnable(GL_DEPTH);


        mRenderer.Render(mSceneTree,mCamera);

        
        // glDrawElements(GL_TRIANGLES,cast(int) mObj.mTriangles, GL_UNSIGNED_INT, null);

        // Final step is to present what we have copied into
        // video memory
        // SDL_GL_SwapWindow(mWindow);
    }

    /// Process 1 frame
    void AdvanceFrame(SimulationSettings settings = null){
        Input();
        Update(settings);
        Render();
        SDL_Delay(16);
    }

    /// Main application loop
    void Loop(){
        // Setup the graphics scene
        
        SetupScene();
        // Run the graphics application loop
        while(mGameIsRunning){
            AdvanceFrame();
        }
    }
}
