shader_type spatial;
// Camera-facing sprites drawn as SDF shapes. Instance colour carries tint and
// alpha; INSTANCE_CUSTOM.x picks the shape, .y spins it, .z is a seed.
// Shapes: 0 soft puff, 1 sparkle, 2 heart, 3 petal, 4 leaf, 5 snow, 6 rain streak, 7 glow mote
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
varying vec4 custom;
varying vec4 tint;
void vertex(){
    custom = INSTANCE_CUSTOM;
    tint = COLOR;
    float s = length(MODEL_MATRIX[0].xyz);
    if (custom.x < 2.5 || custom.x > 4.5) {
        // Billboards face the camera; petals and leaves keep their own tumble.
        MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0]*s, INV_VIEW_MATRIX[1]*s, INV_VIEW_MATRIX[2]*s, MODEL_MATRIX[3]);
        if (custom.x > 5.5 && custom.x < 6.5) MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0]*s*0.12, vec4(0.0,-s*1.6,0.0,0.0), INV_VIEW_MATRIX[2]*s, MODEL_MATRIX[3]);
    }
}
float heart(vec2 p){
    p.y = -p.y + 0.25;
    p *= 1.25;
    float a = atan(p.x,p.y)/3.141593;
    float r = length(p);
    float h = abs(a);
    float d = (13.0*h - 22.0*h*h + 10.0*h*h*h)/(6.0-5.0*h);
    return r - d*0.5;
}
void fragment(){
    vec2 p = UV*2.0-1.0;
    float c = cos(custom.y), s = sin(custom.y);
    p = mat2(vec2(c,-s),vec2(s,c))*p;
    float a = 0.0;
    vec3 col = tint.rgb;
    int shape = int(custom.x+0.5);
    if (shape == 0) { a = smoothstep(1.0,0.2,length(p)); a *= a; }
    else if (shape == 1) {
        float d = abs(p.x)*abs(p.y);
        a = smoothstep(0.03,0.0,d)*smoothstep(1.0,0.2,length(p)) + smoothstep(0.35,0.0,length(p));
        col = mix(col, vec3(1.0), smoothstep(0.3,0.0,length(p)));
    }
    else if (shape == 2) { float d = heart(p); a = smoothstep(0.04,-0.02,d); col = mix(col*0.8,col*1.15,smoothstep(0.2,-0.4,p.y)); }
    else if (shape == 3) {
        vec2 q = p*vec2(1.6,1.0);
        float d = length(q - vec2(0.0,0.15)) - 0.8 + 0.25*smoothstep(0.6,1.0,p.y)*(1.0-abs(p.x)*4.0);
        a = smoothstep(0.05,-0.05,d);
        col = mix(col, vec3(1.0,0.95,0.97), smoothstep(-0.8,0.6,p.y)*0.5);
    }
    else if (shape == 4) {
        vec2 q = p*vec2(2.2,1.0);
        a = smoothstep(0.05,-0.05,length(q)-0.95);
        col *= 0.85 + 0.25*smoothstep(0.08,0.0,abs(p.x));
    }
    else if (shape == 5) { a = smoothstep(1.0,0.4,length(p)); }
    else if (shape == 6) { a = smoothstep(1.0,0.0,abs(p.x))*smoothstep(1.0,0.6,abs(p.y)); }
    else { a = smoothstep(1.0,0.0,length(p)); a = a*a*a; col *= 1.0 + 1.5*a; }
    if (a*tint.a < 0.01) discard;
    ALBEDO = col;
    ALPHA = a*tint.a;
}
