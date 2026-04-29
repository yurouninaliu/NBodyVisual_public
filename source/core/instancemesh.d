/// This file represents a mesh abstraction.
module instancemesh;

import std.stdio;
import std.math;

import linear;
import material, texturematerial;
import scene, mesh;
import surface, objgeometry;

import bindbc.opengl;


class InstanceMeshNode : ISceneNode{
    ISurface mGeometry;
    IMaterial mMaterial; // The 'shaders' and textures needed to render our mesh
    mat4[] mInstanceMatrices;
    mat4[] mOriginalInstanceMatrices;
    GLuint mInstanceVBO; 
    GLuint mInstanceVAO;

    float mRocktime = 0.0f;
    vec3 mLocalCenterOffset;
    bool mEnableRotation = true;
    vec3 mRotationAxis = vec3(0.0f, 1.0f, 0.0f);
    float mRotationSpeed = 0.0015f;

    this(string name, ISurface geometry, IMaterial material, mat4[] instanceMatrices, bool enableRotation = true, vec3 rotationAxis = vec3(0.0f, 1.0f, 0.0f), float rotationSpeed = 0.0015f){
        mNodeName = name;
        mGeometry = geometry;
        mMaterial = material;
        mInstanceMatrices = instanceMatrices;
        mOriginalInstanceMatrices = instanceMatrices.dup;
        mEnableRotation = enableRotation;
        mRotationAxis = Normalize(rotationAxis);
        mRotationSpeed = rotationSpeed;
        foreach (ref m; mInstanceMatrices)
            m = MatrixTranspose(m);

    auto surface = cast(SurfaceObj)mGeometry;

    glGenVertexArrays(1, &mInstanceVAO);
    glBindVertexArray(mInstanceVAO);

    glBindBuffer(GL_ARRAY_BUFFER, surface.mVBO);
    glEnableVertexAttribArray(0);
    glVertexAttribPointer(0, 3, GL_FLOAT, GL_FALSE, GLfloat.sizeof * 8, cast(void*)0);
    glEnableVertexAttribArray(1);
    glVertexAttribPointer(1, 2, GL_FLOAT, GL_FALSE, GLfloat.sizeof * 8, cast(void*)(GLfloat.sizeof * 3));
    glEnableVertexAttribArray(2);
    glVertexAttribPointer(2, 3, GL_FLOAT, GL_FALSE, GLfloat.sizeof * 8, cast(void*)(GLfloat.sizeof * 5));

    glBindBuffer(GL_ELEMENT_ARRAY_BUFFER, surface.mIBO);

        glGenBuffers(1, &mInstanceVBO);
        glBindBuffer(GL_ARRAY_BUFFER, mInstanceVBO);
        glBufferData(GL_ARRAY_BUFFER, mInstanceMatrices.length * mat4.sizeof, mInstanceMatrices.ptr, GL_STATIC_DRAW);

        

        for (int i = 0; i < 4; i++){
            glEnableVertexAttribArray(3 + i); 
            glVertexAttribPointer(3 + i, 4, GL_FLOAT, GL_FALSE, mat4.sizeof, cast(void*)(i * vec4.sizeof));
            glVertexAttribDivisor(3 + i, 1); 
        }

    glBindVertexArray(0);
        
    }

    override void Update(){

        mat4 parentTransform = ComputeParentTransform();
        mat4 rotation = MatrixMakeIdentity();
        if (mEnableRotation) {
            mRocktime += mRotationSpeed;
            mRocktime = fmod(mRocktime, 2.0f * PI);
            rotation = MatrixMakeAxisRotation(mRotationAxis, mRocktime);
        }
        
        foreach (i, ref m; mInstanceMatrices){
            mat4 model = mOriginalInstanceMatrices[i];
            model = parentTransform * MatrixMakeTranslation(mLocalCenterOffset) * rotation * model;
            m = MatrixTranspose(model);
        }

        glBindBuffer(GL_ARRAY_BUFFER, mInstanceVBO);
        glBufferData(GL_ARRAY_BUFFER, mInstanceMatrices.length * mat4.sizeof, mInstanceMatrices.ptr, GL_STATIC_DRAW);

        /// Update the material
        mMaterial.Update();

        // Update the model matrix based on the mesh we are attached to
        // mMaterial.mUniformMap["uModel"].Set(mModelMatrix.DataPtr());

        // Update all of the uniform values
        // This will happen prior to the draw call
        foreach(u ; mMaterial.mUniformMap){
            u.Transfer();
        }

        /// Render the Mesh
        // Draw our arrays
        // mGeometry.Render();

    glBindVertexArray(mInstanceVAO);

        glDrawElementsInstanced(GL_TRIANGLES, cast(int)((cast(SurfaceObj)mGeometry).mIndices.length), GL_UNSIGNED_INT, cast(void*)0, cast(int)mInstanceMatrices.length);

    glBindVertexArray(0);

    }

    /// Return the material associated with the mesh
    IMaterial GetMaterial(){
        return mMaterial;
    }

    /// Return the geometry associated with the mesh
    ISurface GetGeometry(){
        return mGeometry;
    }


    mat4 ComputeParentTransform(){
        mat4 parentTransform = MatrixMakeIdentity();
        ISceneNode parent = mParent;
        if (parent !is null) {
            auto meshParent = cast(MeshNode)parent;
            if (meshParent !is null) {
                parentTransform = meshParent.mOrbit * parentTransform;
            }
        }
        return parentTransform;
    }

    void SetInstanceMatrices(mat4[] instanceMatrices){
        mInstanceMatrices = instanceMatrices.dup;
        mOriginalInstanceMatrices = instanceMatrices.dup;
        foreach (ref m; mInstanceMatrices) {
            m = MatrixTranspose(m);
        }
        glBindBuffer(GL_ARRAY_BUFFER, mInstanceVBO);
        glBufferData(GL_ARRAY_BUFFER, mInstanceMatrices.length * mat4.sizeof, mInstanceMatrices.ptr, GL_STATIC_DRAW);
    }

    void SetRotationAxis(vec3 axis){
        mRotationAxis = Normalize(axis);
    }

    void SetRotationSpeed(float speed){
        mRotationSpeed = speed;
    }

    private mat4 MatrixMakeAxisRotation(vec3 axis, float radians){
        vec3 unitAxis = Normalize(axis);
        float x = unitAxis.x;
        float y = unitAxis.y;
        float z = unitAxis.z;
        float c = cos(radians);
        float s = sin(radians);
        float t = 1.0f - c;

        mat4 result = MatrixMakeIdentity();
        result[0] = t * x * x + c;
        result[1] = t * x * y - s * z;
        result[2] = t * x * z + s * y;

        result[4] = t * x * y + s * z;
        result[5] = t * y * y + c;
        result[6] = t * y * z - s * x;

        result[8] = t * x * z - s * y;
        result[9] = t * y * z + s * x;
        result[10] = t * z * z + c;

        return result;
    }



    
}

