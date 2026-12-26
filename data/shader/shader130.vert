#version 130

attribute vec2 texcoord;
attribute vec2 position;
attribute vec4 diffuse;

uniform mat4 modelviewprojection;

varying vec2 texcoord_var;
varying vec4 diffuse_var;

void main(void)
{
  texcoord_var = texcoord;
  diffuse_var = diffuse;
  gl_Position = modelviewprojection * vec4(position, 0.0, 1.0);
}

/* EOF */
