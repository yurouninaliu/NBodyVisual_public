/// This represents a camera abstraction.
module camera;

import linear;
import std.stdio;
import bindbc.opengl;
import std.math : sin, cos;

/// Camera abstraction.
class Camera{
    mat4 mViewMatrix;
    mat4 mProjectionMatrix;

    vec3 mEyePosition;          /// This is our 'translation' value
    // Axis of the camera
    vec3 mUpVector;             /// This is 'up' in the world
    vec3 mForwardVector;        /// This is on the camera axis
    vec3 mRightVector;          /// This is where 'right' is

    /// Constructor for a camera
    this(float windowWidth = 640, float windowHeight = 640){
        mViewMatrix = MatrixMakeIdentity();
        UpdateProjectionMatrix(windowWidth, windowHeight);
        mEyePosition    = vec3(0.0f, 0.0f, 40.0f);
        mForwardVector  = vec3(0.0f, 0.0f, -1.0f);
        mUpVector       = vec3(0.0f,1.0f,0.0f);
        mRightVector    = vec3(1.0f, 0.0f, 0.0f);
        UpdateViewMatrix();
    }

    void UpdateProjectionMatrix(float windowWidth, float windowHeight) {
        float aspect = windowWidth / windowHeight;
        mProjectionMatrix = MatrixMakePerspective(90.0f.ToRadians, aspect, 0.1f, 1000.0f);
    }

    /// Position the eye of the camera in the world
    void SetCameraPosition(vec3 v){
        mEyePosition = v;
        UpdateViewMatrix();
    }
    /// Position the eye of the camera in the world
    void SetCameraPosition(float x, float y, float z){
        mEyePosition = vec3(x,y,z);
        UpdateViewMatrix();
    }

    /// Builds a matrix for where the matrix is looking
    /// given the following parameters
    mat4 LookAt(vec3 eye, vec3 direction, vec3 up){
    mat4 translation = MatrixMakeTranslation(-mEyePosition);
        
    mat4 look = mat4(mRightVector.x,     mRightVector.y,     mRightVector.z  , 0.0f,
             mUpVector.x,        mUpVector.y,        mUpVector.z     , 0.0f,
            -mForwardVector.x,  -mForwardVector.y,  -mForwardVector.z, 0.0f,
             0.0f, 0.0f, 0.0f, 1.0f);
				// look = look.MatrixTranspose();

        return (look * translation); 
    }

    /// Sets the view matrix and also retrieves it
    /// Retrieves the camera view matrix
    mat4 UpdateViewMatrix(){
        mViewMatrix = LookAt(mEyePosition,
                             mEyePosition + mForwardVector,
                             mUpVector);
        return mViewMatrix;
    }

    private vec3 RotateAroundAxis(vec3 v, vec3 axis, float angle) {
        vec3 unitAxis = axis.Normalize();
        float cosTheta = cos(angle);
        float sinTheta = sin(angle);
        return v * cosTheta + Cross(unitAxis, v) * sinTheta + unitAxis * (Dot(unitAxis, v) * (1.0f - cosTheta));
    }

    void RotateYawPitch(float yawRadians, float pitchRadians) {
        mForwardVector = mForwardVector.Normalize();
        if (yawRadians != 0.0f) {
            mForwardVector = RotateAroundAxis(mForwardVector, mUpVector, yawRadians).Normalize();
        }
        if (pitchRadians != 0.0f) {
            mForwardVector = RotateAroundAxis(mForwardVector, mRightVector, pitchRadians).Normalize();
        }

        mRightVector = Cross(mForwardVector, mUpVector).Normalize();
        mUpVector = Cross(mRightVector, mForwardVector).Normalize();
        // writeln("mRightVector: ", mRightVector);
        // writeln("mUpVector: ", mUpVector);
        // writeln("mForwardVector: ", mForwardVector);
        UpdateViewMatrix();
    }

    void MouseLook(int mouseX, int mouseY){
        UpdateViewMatrix();
        // TODO 

        static bool firstMouse = true;
        static lastX = 0;
        static lastY = 0;
        if(firstMouse){
            firstMouse = false;
            lastX = mouseX;
            lastY = mouseY;
        }

        float deltaX = (mouseX-lastX)*.01;
        float deltaY = (mouseY-lastY)*.01;

//        import std.stdio;
//        writeln("last : (",lastX,",",lastY,")");
//        writeln("cur  : (",mouseX,",",mouseY,")");
//        writeln("delta: (",deltaX,",",deltaY,")");


        mForwardVector = mForwardVector.Normalize();
        mForwardVector = mat3(MatrixMakeYRotation(deltaX)) * mForwardVector;
		mForwardVector = mForwardVector.Normalize();

		mRightVector = Cross(mForwardVector,mUpVector);
		mRightVector = mRightVector.Normalize();

        lastX = mouseX;
        lastY = mouseY;

    }

    void MoveForward(){
        UpdateViewMatrix();
        SetCameraPosition(mEyePosition.x + mForwardVector.x, 
														mEyePosition.y + mForwardVector.y,
														mEyePosition.z + mForwardVector.z);
    }

    void MoveBackward(){
        UpdateViewMatrix();
        SetCameraPosition(mEyePosition.x - mForwardVector.x, 
												  mEyePosition.y - mForwardVector.y,
												  mEyePosition.z - mForwardVector.z);
    }

    void MoveLeft(){
        UpdateViewMatrix();
        // TODO 
		
        SetCameraPosition(mEyePosition.x - mRightVector.x, 
										      mEyePosition.y - mRightVector.y,
												  mEyePosition.z - mRightVector.z);

    }

    void MoveRight(){
        UpdateViewMatrix();
        // TODO 
        SetCameraPosition(mEyePosition.x + mRightVector.x, 
					      					mEyePosition.y + mRightVector.y,
						  						mEyePosition.z + mRightVector.z);
    }

    void MoveUp(){
        UpdateViewMatrix();
        // TODO 
        SetCameraPosition(mEyePosition.x + mUpVector.x, 
					     						 mEyePosition.y + mUpVector.y,
						  						 mEyePosition.z + mUpVector.z);
    }

    void MoveDown(){
        UpdateViewMatrix();
        // TODO 
        SetCameraPosition(mEyePosition.x - mUpVector.x, 
					     						 mEyePosition.y - mUpVector.y,
						  						 mEyePosition.z - mUpVector.z);
    }
}
