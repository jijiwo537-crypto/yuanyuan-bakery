shader_type spatial;
// What you see through the glass: a sunny lawn with flowers and swaying tree
// shadows below the horizon, sky and clouds above. It is computed from the
// real view ray, so it shifts with parallax as the camera orbits. Daylight,
// rain (streaks, beads, dark lawn) and snow (white ground, flakes) are uniforms.
render_mode unshaded, cull_disabled;
uniform vec3 sky_top : source_color = vec3(0.55,0.75,0.9);
uniform vec3 sky_horizon : source_color = vec3(0.98,0.9,0.75);
uniform vec3 lawn : source_color = vec3(0.5,0.72,0.35);
uniform vec3 light_tint : source_color = vec3(1.0);
uniform float brightness = 1.0;
uniform float rain = 0.0;
uniform float snow = 0.0;
uniform float night = 0.0;
varying vec3 world_pos;
float hash(vec2 p){ return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float noise(vec2 p){
    vec2 i = floor(p), f = fract(p);
    vec2 u = f*f*(3.0-2.0*f);
    return mix(mix(hash(i),hash(i+vec2(1,0)),u.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),u.x),u.y);
}
float fbm(vec2 p){ float a = 0.5, s = 0.0; for(int i=0;i<4;i++){ s += a*noise(p); p *= 2.03; a *= 0.5; } return s; }
void vertex(){ world_pos = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; }
void fragment(){
    vec3 dir = normalize(world_pos - CAMERA_POSITION_WORLD);
    vec3 col;
    if (dir.y < -0.02) {
        // Ground seen through the window, as if 2.5 m below the sill.
        float d = 2.5/(-dir.y);
        vec2 g = world_pos.xz + dir.xz*d;
        float stripes = 0.5+0.5*sin(g.x*0.9+g.y*0.4);
        col = lawn*(0.82+0.18*stripes)*(0.85+0.3*fbm(g*0.7));
        // Flower dots.
        vec2 cell = floor(g*1.6);
        float f = hash(cell);
        vec2 fp = fract(g*1.6)-0.5;
        if (f > 0.82 && length(fp) < 0.16) col = mix(col, f > 0.93 ? vec3(1.0,0.75,0.82) : vec3(1.0,0.97,0.86), 0.9);
        // Moving dappled shade from the trees.
        float shade = smoothstep(0.45,0.62,fbm(g*0.35+vec2(TIME*0.05,TIME*0.03)+0.3*sin(TIME*0.6)));
        col *= mix(1.0,0.72,shade*(1.0-rain*0.6));
        float far = clamp(d/40.0,0.0,1.0);
        col = mix(col, sky_horizon, far*0.7);
        col = mix(col, vec3(0.95,0.97,1.0), snow*0.85*(0.7+0.3*fbm(g*2.0)));
        col *= 1.0 - rain*0.25;
    } else {
        float h = clamp(dir.y*2.5,0.0,1.0);
        col = mix(sky_horizon, sky_top, h);
        float cloud = smoothstep(0.5,0.8,fbm(dir.xz/(dir.y+0.12)*1.3+vec2(TIME*0.02,0.0)));
        col = mix(col, mix(vec3(1.0),vec3(0.75,0.78,0.85),rain+snow*0.4), cloud*(0.65+0.35*max(rain,snow)));
        // Distant tree line.
        float ridge = 0.06+0.05*fbm(vec2(atan(dir.x,dir.z)*6.0,0.0));
        if (dir.y < ridge) col = mix(lawn*0.55, vec3(0.92,0.95,1.0), snow*0.7);
        col = mix(col, vec3(0.05,0.07,0.16), night*0.5*h);
        // Stars at night.
        float st = step(0.995, hash(floor(dir.xz/(dir.y+0.1)*80.0)));
        col += st*night*0.8*h;
    }
    col *= light_tint*brightness;
    // Rain: streaks and beads on the glass itself.
    vec2 uvw = world_pos.xz*3.0 + vec2(world_pos.y*0.0);
    vec2 glass = vec2(world_pos.x+world_pos.z, world_pos.y);
    float streak = smoothstep(0.985,1.0,hash(vec2(floor(glass.x*40.0),0.0))) * smoothstep(0.0,0.4,fract(glass.y*0.6+TIME*1.5*hash(vec2(floor(glass.x*40.0),3.0))));
    float bead = smoothstep(0.12,0.0,length(fract(glass*vec2(9.0,7.0))-0.5)) * step(0.82,hash(floor(glass*vec2(9.0,7.0))));
    col = mix(col, vec3(0.9,0.95,1.0), rain*(streak*0.5+bead*0.35));
    // Snowflakes drifting past.
    vec2 sp = glass*vec2(6.0,6.0) + vec2(sin(TIME*0.7)*0.4, TIME*0.8);
    float flake = smoothstep(0.1,0.0,length(fract(sp)-0.5)) * step(0.86,hash(floor(sp)));
    col = mix(col, vec3(1.0), snow*flake);
    // Glass sheen.
    col = mix(col, vec3(1.0), 0.08+0.06*smoothstep(0.2,0.0,abs(fract((glass.x+glass.y)*0.4)-0.5)));
    ALBEDO = col;
}
