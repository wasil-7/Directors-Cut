vec3 color_assist(vec3 c, int mode) {
    vec3 simulated = c;
    if (mode == 1) simulated = vec3(dot(c, vec3(0.567,0.433,0.0)), dot(c, vec3(0.558,0.442,0.0)), dot(c, vec3(0.0,0.242,0.758)));
    if (mode == 2) simulated = vec3(dot(c, vec3(0.625,0.375,0.0)), dot(c, vec3(0.7,0.3,0.0)), dot(c, vec3(0.0,0.3,0.7)));
    if (mode == 3) simulated = vec3(dot(c, vec3(0.95,0.05,0.0)), dot(c, vec3(0.0,0.433,0.567)), dot(c, vec3(0.0,0.475,0.525)));
    vec3 error = c - simulated;
    if (mode == 1 || mode == 2) c += vec3(0.0, 0.7 * error.r + error.g, 0.7 * error.r + error.b);
    if (mode == 3) c += vec3(0.7 * error.b + error.r, 0.7 * error.b + error.g, 0.0);
    return clamp(c, vec3(0.0), vec3(1.0));
}
