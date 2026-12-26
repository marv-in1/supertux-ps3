#version 130

uniform sampler2D diffuse_texture;
uniform sampler2D displacement_texture;
uniform sampler2D framebuffer_texture;
uniform mat4 fragcoord2uv;
uniform float backbuffer;
uniform float game_time;
uniform vec2 animate;
uniform vec2 displacement_animate;
uniform bool is_displacement;
uniform int blur;

varying vec4 diffuse_var;
varying vec2 texcoord_var;

void main(void)
{
  if (backbuffer == 0.0 || !is_displacement || blur != 0)
  {
    vec4 color = diffuse_var * texture2D(diffuse_texture, texcoord_var.st + (animate * game_time));
    if (blur != 0)
    {
      // RSXGL has no glBlitFramebuffer.  Keep the PS3 blur path to one
      // inexpensive tap until a console probe justifies a larger kernel.
      vec2 uv = (fragcoord2uv * vec4(gl_FragCoord.xy, 0.0, 1.0)).xy;
      uv.y = 1.0 - uv.y;
      vec4 back_color = texture2D(framebuffer_texture, uv);
      gl_FragColor = vec4(mix(color.rgb, back_color.rgb, 0.25 * color.a), 1.0);
    }
    else
    {
      gl_FragColor = color;
    }
  }
  else if (is_displacement)
  {
    vec4 pixel = texture2D(displacement_texture, texcoord_var.st + (displacement_animate * game_time));
    vec2 displacement = (pixel.rg - vec2(0.5, 0.5)) * 255.0;
    float alpha = pixel.a;

    vec2 uv = (fragcoord2uv * vec4(gl_FragCoord.xy + displacement * alpha, 0.0, 1.0)).xy;
    uv = vec2(uv.x, 1.0 - uv.y);
    vec4 back_color = texture2D(framebuffer_texture, uv);

    vec4 color = diffuse_var * texture2D(diffuse_texture, texcoord_var.st + (animate * game_time));
    gl_FragColor = vec4(mix(color.rgb, back_color.rgb, alpha), color.a);
  }
}

/* EOF */
