#version 410 core

layout(location=0) in vec3 aPosition;
layout(location=1) in float aAlpha;

out float vAlpha;

uniform mat4 uView;
uniform mat4 uProjection;
uniform float uPointSize;

void main()
{
    vAlpha = aAlpha;
    vec4 finalPosition = uProjection * uView * vec4(aPosition, 1.0f);
    gl_Position = vec4(finalPosition.x, finalPosition.y, finalPosition.z, finalPosition.w);
    gl_PointSize = uPointSize;
}
