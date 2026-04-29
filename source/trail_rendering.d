module trail_rendering;

import bindbc.opengl;
import linear;
import material;
import scene;
import surface;
import uniform;

class TrailSurface : ISurface {
    GLuint mVBO;
    size_t mPointCount;
    size_t mCapacity;

    this(size_t capacity) {
        mCapacity = capacity;
    }

    void SetUp() {
        glGenVertexArrays(1, &mVAO);
        glBindVertexArray(mVAO);

        glGenBuffers(1, &mVBO);
        glBindBuffer(GL_ARRAY_BUFFER, mVBO);
        glBufferData(GL_ARRAY_BUFFER, cast(GLsizeiptr)(mCapacity * 4 * GLfloat.sizeof), null, GL_DYNAMIC_DRAW);

        glEnableVertexAttribArray(0);
        glVertexAttribPointer(0, 3, GL_FLOAT, GL_FALSE, GLfloat.sizeof * 4, cast(void*)0);
        glEnableVertexAttribArray(1);
        glVertexAttribPointer(1, 1, GL_FLOAT, GL_FALSE, GLfloat.sizeof * 4, cast(void*)(GLfloat.sizeof * 3));

        glBindVertexArray(0);
        glDisableVertexAttribArray(0);
        glDisableVertexAttribArray(1);
    }

    void UpdateVertices(float[] vertices, size_t pointCount) {
        if (pointCount == 0) {
            mPointCount = 0;
            return;
        }
        if (pointCount > mCapacity) {
            mCapacity = pointCount;
        }
        size_t needed = pointCount * 4;
        if (vertices.length < needed) {
            mPointCount = 0;
            return;
        }
        glBindBuffer(GL_ARRAY_BUFFER, mVBO);
        glBufferData(GL_ARRAY_BUFFER, cast(GLsizeiptr)(mCapacity * 4 * GLfloat.sizeof), null, GL_DYNAMIC_DRAW);
        glBufferSubData(GL_ARRAY_BUFFER, 0, cast(GLsizeiptr)(needed * GLfloat.sizeof), vertices.ptr);
        mPointCount = pointCount;
    }

    override void Render() {
        if (mPointCount == 0) {
            return;
        }
        glBindVertexArray(mVAO);
        glDrawArrays(GL_POINTS, 0, cast(int)mPointCount);
        glBindVertexArray(0);
    }
}

class TrailNode : ISceneNode {
    TrailSurface mSurface;
    IMaterial mMaterial;
    vec3 mColor;
    float mPointSize;

    this(string name, TrailSurface surface, IMaterial material, vec3 color, float pointSize) {
        mNodeName = name;
        mSurface = surface;
        mMaterial = material;
        mColor = color;
        mPointSize = pointSize;
    }

    void UpdatePoints(float[] vertices, size_t pointCount) {
        if (mSurface is null) {
            return;
        }
        mSurface.UpdateVertices(vertices, pointCount);
    }

    override void Update() {
        if (mSurface is null || mMaterial is null) {
            return;
        }
        mMaterial.Update();
        if ("uColor" in mMaterial.mUniformMap) {
            mMaterial.mUniformMap["uColor"].Set(mColor.DataPtr());
        }
        if ("uPointSize" in mMaterial.mUniformMap) {
            mMaterial.mUniformMap["uPointSize"].Set(mPointSize);
        }
        foreach (u; mMaterial.mUniformMap) {
            u.Transfer();
        }

        glEnable(GL_BLEND);
        glBlendFunc(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA);
        glEnable(GL_PROGRAM_POINT_SIZE);
        glEnable(GL_DEPTH_TEST);
        glDepthMask(GL_FALSE);

        mSurface.Render();

        glDepthMask(GL_TRUE);
        glDisable(GL_BLEND);
    }
}
