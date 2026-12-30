// Compensate for loss of pigment on sub-pixel wisps, without sampling the world.
// 'amount' is zero for the control and for expanded art. Clear pixels stay clear.
uniform float amount = 0.0;
uniform vec3 dye = vec3(0.0);
vec4 distance_ink(vec4 source){
    if (amount < 0.0001) return source;
    float u = source.a;
    float rim = smoothstep(0.035,0.23,u)*(1.0-smoothstep(0.43,0.88,u));
    float accent = amount*rim;
    float white = min(source.r, min(source.g, source.b));
    float t = 1.0-smoothstep(0.4,0.89,white);
    vec3 pigment = mix(source.rgb,dye,0.49*accent*t);
    float coverage = u + min(0.92*amount,0.93)*u*(1.0-u)*(1.0-smoothstep(0.42,0.94,u));
    return vec4(pigment,coverage);
}

