// =============================================================
//  hyperspace.glsl  —  custom shader for Ghostty / Zonvie
//
//  Normal space, then a periodic Star Wars lightspeed jump.
//
//  Choreography
//    1. cruise   : a still, uniform starfield. A few stars blaze far
//                  brighter than the rest -- the nearby suns.
//    2. entry    : the stars on screen begin to stretch into tails.
//    3. build    : tails lengthen; more and more stars stream in.
//    4. accelerate: the field flies forward faster and faster.
//    5. climax   : radial speed-lines fill the screen, blinding white.
//    6. arrival  : a flash, and a DIFFERENT starfield (new suns).
//
//  Performance: the streaks are a radial ZOOM-BLUR of a cheap cell
//  starfield -- cost depends on the blur sample count K, NOT on the
//  number of stars, so density is essentially free. In cruise K=1, so
//  the blur collapses to the plain static field (and idle frames are
//  cheap). The same field is shown throughout, so the very stars you
//  see in cruise are the ones that stretch.
//
//  Setup
//    Ghostty (~/.config/ghostty/config):
//      custom-shader = /abs/path/hyperspace.glsl
//      custom-shader-animation = true
//    Zonvie (config.toml):
//      [shaders]
//      paths = ["/abs/path/hyperspace.glsl"]      (absolute path!)
//  Opaque-safe compositing (luminance key) -- no transparency needed.
// =============================================================

// ---------------- tunables -----------------------------------
const float WARP_INTERVAL = 16.0; // cruise seconds between warps (0 = never warp)
const float ENTRY_DUR     = 4.0;  // warp entry length (tails grow outward)
const float EXIT_DUR      = 4.0;  // warp exit length (lines converge)
// derived timeline (do not edit)
const float CYCLE  = WARP_INTERVAL + ENTRY_DUR + EXIT_DUR;
const float JUMP_T = WARP_INTERVAL;                 // warp begins
const float PEAK_T = WARP_INTERVAL + ENTRY_DUR;     // field swap flash
const float EXIT_T = CYCLE;                         // arrival (cycle end)

const float EMAX      = 1.1;    // entry stretch: how far each line extends outward
const float CONV      = 0.96;   // exit stretch: inward tails reach near the centre (<1)
const float SLOW_T    = 0.7;    // seconds the tail spends slowly starting to extend
const float SLOW_FRAC = 0.08;   // small length reached by the end of that slow onset
const int   KMAX      = 12;     // motion-blur sample cap (20 for the original quality)
const int   KMIN      = 4;      // short-streak samples; clamped to KMAX
const float EL        = 18.0;   // radial stretch of each sample (joins streaks)

const float STAR_GAIN = 1.45;   // overall brightness
const float WARP_GLOW = 5.0;    // extra streak brightness during the jump
const float STAR_PX   = 0.0007; // star radius in screen heights (thin points/lines)
const float DENS      = 1.0;    // cruise field density (count ~ DENS^2)
const float REVEAL    = 0.10;   // how visible the faint suns are before the jump
const float SPIKE_TIME= 2.2;    // seconds for the bright suns' spikes to extend

const int   HERO_MAX  = 3;      // up to this many extra-bright nearby suns
const float HERO_GAIN = 2.3;    // their brightness
const float HERO_WHIP  = 14.0;  // speed the hero's entry streak flies outward at warp start
const float HERO_FLASH = 7.0;   // decay rate of that streak (~0.5s to vanish)
const float HERO_EXIT  = 0.875; // exit progress at which it appears (~0.5s before arrival converges)
const float HERO_CONV  = 0.12;  // length of the appearance converging tail (quite short, unlike other stars)
const float BLUE_PROB  = 0.10;  // chance a sky has a small rare blue glowing star (random position)

// ---- very rare: a close, dazzling "blaze sun" (like the Sun seen from the ISS) -
const float BLAZE_PROB  = 0.01;   // chance a destination has this blaze sun (1%)
const float BLAZE_GAIN  = 16.0;  // core brightness (blows out to white)
const float BLAZE_BLOOM = 0.06;  // radius of the wide glare (screen heights)
const float BLAZE_SPIKE = 0.28;  // sunburst ray length (screen heights; fully gone by this distance)
const float BLAZE_FLARE = 0.16;  // strength of the lens-flare ghosts (0 = off)
const float BLAZE_RING  = 0.34;  // inner radius of the placement ring (avoid centre, push to the edges; height units)
const float BLAZE_WHIP  = 160.0; // speed the entry streak flies outward at warp start
const float BLAZE_FLASH = 72.0;  // decay rate of that streak (higher = vanishes faster; ~0.05s)

// ---- realism: colour spread, rare close stars, galactic plane -----
const float NEAR_RARE = 0.991;  // rarity threshold for a "nearby" brighter star
                                // (higher = rarer; ~0.9% of cells above 0.991)
const float NEAR_GLOW = 0.12;   // soft halo of those rare stars (NO spikes -- that
                                // stays exclusive to the hero "dazzling" suns)
const float GAL_WIDTH = 0.17;   // thickness of the galactic band (screen heights)
const float GAL_DENS  = 4.0;    // extra star density along the disk (piles up at the bulge)
const float GAL_GLOW  = 0.24;   // brightness of the band's diffuse (unresolved) glow
const float GAL_BULGE = 0.5;    // along-band size of the bright galactic centre (bulge)
const float GAL_GRAIN = 0.05;   // baseline carpet-point brightness (just above the fog)
const float GAL_DUST  = 0.96;   // darkness of the local dark gas clouds over the bulge (0..1)
const float GAL_STIPPLE= 0.62;  // dark-dot stipple over the fog (granular "tiny-star" texture; 0..1)

// ---- galactic-disk variants -----
//  The NEAR/MID edge-on BAND (the Milky Way overhead) rolls on the ordinary disk
//  gate (~50% of skies). GAL_MID_PROB is the fraction of those bands that show the
//  MID spindle (tapered band + pink HII knots) rather than the plain near band.
//  The FAR inclined spiral seen whole (Andromeda-like: bright core, blue arms, dust
//  lanes) is a SEPARATE, rare, self-contained object -- GAL_FAR_PROB is its chance
//  per sky, INDEPENDENT of the band gate (like a rare destination feature).
const float GAL_MID_PROB = 0.30; // fraction of edge-on bands that are the mid spindle
const float GAL_FAR_PROB = 0.02; // chance a sky hosts the far inclined spiral (2%)
const float GAL_FORCE    = 0.0;  // debug: force a band disk on every sky (0 = normal)
// length of the galactic NUCLEUS's warp trail as a fraction of a normal star
// streak (the bright core stretches/converges only ~1/5 as far as the field).
const float GAL_NUC_TRAIL = 0.2;

// ---- rare destination regions (rolled per jump from the seed) ------
const float NEBULA_PROB = 0.08; // chance a destination drops you inside a nebula (rare)
const float NEBULA_GAIN = 0.38; // nebula brightness (keep gentle so text stays legible)
const float NEB_STAR_GAIN = 1.3;  // brightness of the nebula's embedded stars (white core)
const float NEB_STAR_RARE = 0.84; // sparseness of those stars (higher = fewer, scattered)
const float NEB_STAR_DENS = 0.48; // only host stars where the gas density exceeds this
const float NEB_STAR_TINT = 0.7;  // how much the halo takes the gas colour (core stays white)
const float M42_SIZE   = 0.04;  // Orion (M42)-style nebula radius (~hero-star footprint; height units)
const float VIVID_SIZE = 0.01;  // vivid (Hubble-Orion) nebula radius (height units)

// ---- seeding ------------------------------------------------
// Randomise the FIRST sky per launch by deriving a session constant from
// (iDate.w - iTime). This needs iDate.w to advance smoothly in lockstep with
// iTime. Some platforms (notably Ghostty) quantise iDate.w to WHOLE SECONDS, so
// the difference is a sawtooth and the sky reseeds every second. Leave this 0
// there (rock-steady field); set 1 only if your platform has a sub-second,
// stable iDate.w and you want the starting sky randomised between launches.
#define LAUNCH_RANDOM 0

// ---- compositing (opaque-safe: Ghostty AND Zonvie) ----------
#define BLEND_ALPHA 0           // 1: alpha blend (transparent Ghostty only)
const float BG_LEVEL = 0.12;    // theme background brightness (raise if needed)
const float BG_SOFT  = 0.10;    // glyph-edge softness of the key
// -------------------------------------------------------------

float sq(float x){ return x * x; }

// ---- hashes -------------------------------------------------
float hash11(float p){
    p = fract(p * 0.1031);
    p *= p + 33.33;
    p *= p + p;
    return fract(p);
}
vec2 hash22(vec2 p){
    vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.xx + p3.yz) * p3.zy);
}

// ---- value-noise fbm (galactic dust) ------------------------
float vnoise(vec2 p){
    vec2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    float a = hash11(dot(i, vec2(1.0, 57.0)));
    float b = hash11(dot(i + vec2(1.0, 0.0), vec2(1.0, 57.0)));
    float c = hash11(dot(i + vec2(0.0, 1.0), vec2(1.0, 57.0)));
    float d = hash11(dot(i + vec2(1.0, 1.0), vec2(1.0, 57.0)));
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}
float fbm(vec2 p){
    float s = 0.0, a = 0.5;
    for (int i = 0; i < 4; i++){ s += a * vnoise(p); p *= 2.03; a *= 0.5; }
    return s;
}
// ridged turbulence: |noise| folds create sharp creases -> wispy filaments
float turb(vec2 p){
    float s = 0.0, a = 0.5;
    for (int i = 0; i < 5; i++){ s += a * abs(vnoise(p) * 2.0 - 1.0); p *= 2.07; a *= 0.55; }
    return s;
}
// HIGH-DETAIL fractal noise for the nebula. Many octaves give true multi-scale
// structure (fine wisps, not big blobs); a rotation + offset between octaves
// decorrelates them so the value-noise grid never shows through.
const mat2 NROT = mat2(0.80, 0.60, -0.60, 0.80);
float fbmHi(vec2 p){
    float s = 0.0, a = 0.5, n = 0.0;
    for (int i = 0; i < 7; i++){
        s += a * vnoise(p); n += a;
        p = NROT * p * 2.0 + 11.3; a *= 0.52;
    }
    return s / n;
}
float turbHi(vec2 p){
    float s = 0.0, a = 0.5, n = 0.0;
    for (int i = 0; i < 7; i++){
        s += a * abs(vnoise(p) * 2.0 - 1.0); n += a;
        p = NROT * p * 2.0 + 7.7; a *= 0.52;
    }
    return s / n;
}

// ---- realistic stellar colour from a 0..1 seed --------------
//  Real populations skew COOL (many orange/red dwarfs, fewer white, rare blue).
//  This is a direct polynomial fit of the original pipeline -- a cool-weighted
//  Planckian blackbody (pow(h,2.4) temperature map, ~2900..22000 K) followed by
//  a slight desaturation -- so the look is unchanged while the per-call cost
//  drops from pow + 2*log to a couple of vec3 multiply-adds. That matters: this
//  is evaluated 6+ times per pixel (once per star layer). Two degree-4 segments
//  meet at the t=6600 K kink (h~0.505); fitted max error < 3/255 vs the exact
//  curve, verified offline against the Planckian formula it replaces.
vec3 starColor(float h){
    vec3 c0, c1, c2, c3, c4;                            // per-channel (R,G,B) coeffs
    if (h <= 0.505){
        c0 = vec3( 0.95401,  0.69176,  0.46645);
        c1 = vec3(-0.01010, -0.06114, -0.15086);
        c2 = vec3( 0.22734,  1.41200,  3.21231);
        c3 = vec3( 0.09768,  0.94526, -0.36313);
        c4 = vec3(-0.30375, -2.20492, -2.65259);
    } else {
        c0 = vec3(  7.42132,   4.95419,  1.77939);
        c1 = vec3(-31.24299, -19.29218, -3.79784);
        c2 = vec3( 56.03340,  34.55383,  6.80634);
        c3 = vec3(-45.27378, -27.92664, -5.50023);
        c4 = vec3( 13.74195,   8.48151,  1.67002);
    }
    vec3 col = (((c4 * h + c3) * h + c2) * h + c1) * h + c0;  // Horner, 3 channels
    return clamp(col, 0.0, 1.0);
}

// ---- cheap cell starfield (uniform, any density, O(1)) ------
//  rdir : radial direction (from screen centre); el : radial stretch.
//  A point is thin across (STAR_PX) and stretched ALONG the radial by
//  `el` during warp, so each motion-blur sample is a short dash that
//  joins the next -> continuous thin starlines with few samples.
vec3 cellLayer(vec2 c, float scale, float seed, float pw, float gain,
               vec2 rdir, float el, float zk, float galDen,
               mat2 invSR, float crossAmt){
    vec2 g  = c * scale;
    vec2 id = floor(g);
    vec2 f  = fract(g) - 0.5;
    // per-cell attributes from a good 2D hash with INDEPENDENT offsets --
    // never hash11(dot(id,k)) (its linear argument makes diagonal banding and
    // correlates the tiers); this keeps brightness/colour/type uncorrelated
    // and the placement looking random, not patterned.
    // special stars (near-glow) ONLY on coarse octaves, whose cells are big
    // enough to hold their wide halo; otherwise the halo would be clipped at the
    // cell edge (only this cell is sampled).
    float coarse = step(scale, 45.0);
    // near-glow stars are rare in the field but ALSO concentrate in the bulge core
    // (where galDen is boosted), so the dense centre hosts slightly-bright stars too.
    float bulgeF = clamp((galDen - 1.0) / GAL_DENS, 0.0, 1.0);
    float nearTh = mix(NEAR_RARE, NEAR_RARE - 0.06, bulgeF);
    float near   = coarse * smoothstep(nearTh, 1.0,
                           hash22(id + vec2(seed + 11.0, seed * 1.1 + 4.7)).x);
    float special = near;
    // pull SPECIAL stars toward the cell centre so their wide halo stays inside
    // the cell (no cut-off edges); ordinary points keep full jitter.
    vec2  off = (hash22(id + vec2(seed + 5.0, seed * 0.7 + 9.3)) - 0.5)
                * 0.9 * (1.0 - special * 0.85);
    float size = 1.0 + near * 0.45;
    vec2  rel = f - off;
    float al  = dot(rel, rdir);                       // along the radial
    float pe  = dot(rel, vec2(-rdir.y, rdir.x));      // perpendicular
    float rad = STAR_PX * scale / zk * size;           // /zk -> CONSTANT screen width
    float d2  = sq(pe / max(rad, 1e-4)) + sq(al / max(rad * el, 1e-4));
    float hd2  = sq(pe / max(rad * 6.0, 1e-4)) + sq(al / max(rad * 6.0 * el, 1e-4));
    // Outside both Gaussian footprints, even the brightest possible star is
    // negligible. Skip brightness/colour hashes and powers for empty pixels.
    if (el < 2.0 && d2 > 18.0 && (near == 0.0 || hd2 > 18.0)) return vec3(0.0);
    float core = exp(-d2);
    float halo = near * NEAR_GLOW * exp(-hd2);         // gentle glow for near stars
    float br = pow(hash22(id + vec2(seed + 0.5, seed * 1.3 + 2.1)).x, pw);
    // Reveal faint stars in the disk without enlarging its bright stars.
    br *= mix(galDen, 1.0, br);
    br *= 1.0 + near * 1.3;
    float ch  = hash22(id + vec2(seed + 23.0, seed * 0.9 + 7.1)).x;
    vec3  col = starColor(ch) * br * (core + halo) * gain;
    return col;
}
// log-polar star layer: stars on an (angle, log radius) grid, so the
// on-screen density rises naturally toward the centre (the 1/r^2 of looking
// down the travel direction). Real hashed stars, not a boost. The radial
// tail comes from the zoom sampling, as for the Cartesian layers.
vec3 polarLayer(vec2 q, float angN, float radS, float seed, float pw, float gain){
    float rr = length(q);
    if (rr < 1e-4) return vec3(0.0);
    float a  = atan(q.y, q.x);
    vec2 lp = vec2(a * (angN * 0.1591549), log(rr) * radS);
    vec2 id = floor(lp);
    float aw = mod(id.x, angN);                       // seamless angular wrap
    vec2 hid = vec2(aw, id.y);
    vec2 jj = (hash22(hid + vec2(seed + 5.0, seed * 0.7 + 9.3)) - 0.5) * 0.7;
    vec2 f  = (fract(lp) - 0.5) - jj;
    float br = pow(hash22(hid + vec2(seed + 0.5, seed * 1.3 + 2.1)).x, pw);
    float ch = hash22(hid + vec2(seed + 23.0, seed * 0.9 + 7.1)).x;
    return starColor(ch) * br * exp(-dot(f, f) / sq(0.34)) * gain;
}

// large-scale gas-density proxy for PLACING the embedded nebula stars (cheap:
// low-octave only -- it just needs to follow where the cloud is visibly thick,
// not match the detailed render). ~0..1.
float nebDensity(vec2 p, float seed){
    vec2  q  = p * 1.6 + seed;
    vec2  w1 = vec2(fbm(q + 1.7), fbm(q + vec2(4.3, 2.1)));
    vec2  qq = q + 1.7 * w1;
    float body = fbm(qq);
    float env  = mix(0.35, 1.0, smoothstep(0.10, 0.85, fbm(q * 0.5 + seed + 7.0)));
    return smoothstep(0.34, 0.85, body) * env;
}

// embedded nebula stars: WHITE core (point), halo tinted toward the gas colour.
// A touch larger than the field points, and rendered with the SAME radial
// stretch (rdir/el/zk) as the field, so the zoom-blur streaks them into tails
// during the jump like every other star.
vec3 nebStarLayer(vec2 c, float scale, float so, float seed, vec3 tint,
                  vec2 rdir, float el, float zk){
    vec2  g  = c * scale;
    vec2  id = floor(g);
    vec2  f  = fract(g) - 0.5;
    float present = step(NEB_STAR_RARE, hash22(id + vec2(so + 1.0, so * 1.3 + 2.0)).x);
    if (present < 0.5) return vec3(0.0);                 // sparse: most cells empty
    vec2  off = (hash22(id + vec2(so + 5.0, so * 0.7 + 9.0)) - 0.5) * 0.7;
    vec2  rel = f - off;
    float al  = dot(rel, rdir);                          // along the radial
    float pe  = dot(rel, vec2(-rdir.y, rdir.x));         // perpendicular
    float rad = STAR_PX * scale / zk * 1.8;             // a touch larger than a point
    float d2  = sq(pe / max(rad, 1e-4)) + sq(al / max(rad * el, 1e-4));
    float core = exp(-d2);
    float hd2  = sq(pe / max(rad * 5.0, 1e-4)) + sq(al / max(rad * 5.0 * el, 1e-4));
    // A present cell is mostly empty space. Reject pixels outside the star's
    // widest Gaussian before evaluating the much more expensive gas density.
    if (d2 > 18.0 && hd2 > 18.0) return vec3(0.0);
    // Only evaluate the gas field for cells that actually contain a star.
    float gate = smoothstep(NEB_STAR_DENS, NEB_STAR_DENS + 0.15, nebDensity(c, seed));
    if (gate <= 0.001) return vec3(0.0);
    float halo = exp(-hd2) * 0.30;
    float br   = mix(0.7, 1.0, hash22(id + vec2(so + 3.0, so * 0.9 + 7.0)).y);
    vec3  haloCol = mix(vec3(1.0), tint, NEB_STAR_TINT);
    return (vec3(core) + haloCol * halo) * br * NEB_STAR_GAIN * gate;
}

// dim, numerous star "carpet" for the dense galactic disk: a fine field of
// faint points whose PRESENCE (not brightness) is gated by `amt` (0..1, the
// local disk density), so the bulge fills with countless dim stars while the
// rest of the sky stays clear. Streaks with the field via rdir/el/zk.
vec3 galGrainStars(vec2 c, float scale, float so, vec2 rdir, float el, float zk, float amt){
    if (amt < 0.004) return vec3(0.0);
    vec2  g  = c * scale;
    vec2  id = floor(g);
    vec2  f  = fract(g) - 0.5;
    float present = step(1.0 - amt, hash22(id + vec2(so + 1.0, so * 1.3 + 2.0)).x);
    if (present < 0.5) return vec3(0.0);
    vec2  off = (hash22(id + vec2(so + 5.0, so * 0.7 + 9.0)) - 0.5) * 0.95; // near-full jitter (less grid)
    vec2  rel = f - off;
    float al  = dot(rel, rdir);
    float pe  = dot(rel, vec2(-rdir.y, rdir.x));
    float rad = STAR_PX * scale / zk * 0.9;            // small points
    float d2  = sq(pe / max(rad, 1e-4)) + sq(al / max(rad * el, 1e-4));
    float ch  = hash22(id + vec2(so + 23.0, so * 0.9 + 7.0)).x;
    // the vast majority are faint points only a touch brighter than the fog
    // (GAL_GRAIN baseline, small spread); a high pow() adds a RARE brighter one.
    float h   = hash22(id + vec2(so + 3.0, so * 0.5 + 4.0)).y;
    float br  = GAL_GRAIN * (0.85 + 0.5 * h) + GAL_GRAIN * 6.0 * pow(h, 18.0);
    return starColor(ch) * br * exp(-d2);               // coloured points, no halo
}

// coloured stars scattered over / around the dark dust lanes: small coloured points,
// brighter and denser where `amt`/`gain` say so (the cloud edges). Drawn in front of
// the dust silhouette so they read as foreground/rim stars over the dark lane.
vec3 dustStars(vec2 c, float scale, float so, vec2 rdir, float el, float zk, float amt, float gain){
    if (amt < 0.004) return vec3(0.0);
    vec2  g  = c * scale;
    vec2  id = floor(g);
    vec2  f  = fract(g) - 0.5;
    float present = step(1.0 - amt, hash22(id + vec2(so + 1.0, so * 1.3 + 2.0)).x);
    if (present < 0.5) return vec3(0.0);
    vec2  off = (hash22(id + vec2(so + 5.0, so * 0.7 + 9.0)) - 0.5) * 0.85;
    vec2  d   = f - off;
    // radial streak (identical to a round point at rest: el=1, zk=1). During warp the
    // point stretches along rdir by `el`, exactly like the field stars.
    float al  = dot(d, rdir);                            // along the radial
    float pe  = dot(d, vec2(-rdir.y, rdir.x));           // across it
    float rad = STAR_PX * scale / zk;                    // /zk -> constant screen width
    float d2  = sq(pe / max(rad, 1e-4)) + sq(al / max(rad * el, 1e-4));
    float ch  = hash22(id + vec2(so + 23.0, so * 0.9 + 7.0)).x;
    float h   = hash22(id + vec2(so + 3.0, so * 0.5 + 4.0)).y;
    float br  = (0.45 + 0.55 * h) + 5.0 * pow(h, 14.0); // mostly modest, rare bright ones
    return starColor(ch) * br * exp(-d2) * gain * 0.06; // coloured points
}

// a rare, SMALL blue glowing star at a random on-screen position (NOT tied to the
// bulge): a tiny blue-white core + a faint glow, smaller and dimmer than the hero
// suns, no spikes. Present in only BLUE_PROB of skies. Streaks with the field during
// warp (segment [P*zLo, P*zHi]). Screen-space gaussians -> the glow never clips.
vec3 blueStar(vec2 p, float zLo, float zHi, float seed, mat2 SR, float still, float aspect){
    if (hash11(seed * 5.7 + 3.0) > BLUE_PROB) return vec3(0.0);  // most skies: none
    vec2  hpos = (vec2(hash11(seed * 2.9 + 1.0), hash11(seed * 4.3 + 6.0)) - 0.5)
                 * vec2(aspect, 1.0) * 0.9;             // random on-screen position
    vec2  P   = SR * hpos;                              // into field (pr) space
    float mag = mix(0.6, 1.0, hash11(seed * 1.7 + 8.0));
    vec3  c   = vec3(0.55, 0.72, 1.0);                  // blue-white
    // warp: streak segment [P*zLo, P*zHi] (same as the field) -> a trajectory
    vec2  head = P * zHi, tail = P * zLo;
    vec2  ab = head - tail, ap = p - tail;
    float t  = clamp(dot(ap, ab) / max(dot(ab, ab), 1e-9), 0.0, 1.0);
    vec2  e  = ap - ab * t;
    vec3  col = c * mag * exp(-dot(e, e) / sq(0.0009)) * (1.0 - still);
    // cruise: a tiny blue star with a FAINT glow
    vec2  d  = p - P;
    float r2 = dot(d, d);
    float core = exp(-r2 / sq(0.0007));                // very small core
    float halo = exp(-r2 / sq(0.0030)) * 0.18;         // faint glow (thinned)
    col += c * (core + halo) * mag * still;
    return col * 1.6;
}

// local dark gas clouds over the galactic centre, in TWO tiers for contrast:
//  * broad irregular clouds -- dark but slightly translucent (capped by GAL_DUST)
//  * rarer, smaller, MUCH darker dense cores (Bok globules) -> near-black spots
// Domain-warped fbm makes organic shapes; confined to a region around the centre.
// Returns 0 (clear) .. 1 (fully black).
float galDust(vec2 p, float along, float bd, float gcen, float seed, float detail){
    // Real dark dust (the Great Rift) spreads across MUCH of the bright band width as a
    // MARBLED, FILAMENTARY network -- densest near the midplane (the rift), thinning out
    // sideways, running the length of the plane. Not a thin central lane.
    // band width TAPERS along the plane: THICK at the bulge centre, narrowing toward
    // the ends (matches the fog). The dust runs the whole length but its across-width
    // follows the lens/spindle taper.
    float wT = mix(0.42, 1.0, exp(-sq((along - gcen) / (GAL_BULGE * 1.4))));
    float region = exp(-sq(bd / (GAL_WIDTH * wT * 1.05)));
    if (region < 0.003) return 0.0;
    // denser toward the midplane (the opaque rift).
    float cbias = exp(-sq(bd / (GAL_WIDTH * wT * 0.6)));
    // band-aligned coordinate, gently stretched along the plane.
    vec2  q  = vec2(along * 0.8, bd) * 9.0 + seed * 1.7;
    // HEAVY multi-octave domain warp -> the torn, marbled, distorted look (no smooth blobs).
    vec2  w1 = vec2(fbm(q), fbm(q + 4.3));
    vec2  w2 = vec2(fbm(q * 2.3 + 1.7 * w1 + 5.1), fbm(q * 2.3 + 1.7 * w1 + 9.7));
    vec2  wp = q + 1.6 * w1 + 0.7 * w2;
    // density = warped fbm BODIES with RIDGED turbulence carving veins/tendrils into
    // them at several scales -> the branching filamentary dark-nebula structure, from
    // coarse rifts down to fine wisps.
    float body = fbm(wp);
    float veins= (turb(wp * 1.6 + 2.0) - 0.5) * 0.32;
    // Preserve the broad cloud structure in streaks. Fine detail fades out
    // smoothly during warp, then its noise evaluations are skipped entirely.
    if (detail > 0.0){
        veins += detail * ((turb(wp * 3.9 + 7.0) - 0.5) * 0.22
                         + (turb(wp * 9.0 + 13.0) - 0.5) * 0.13);
    }
    float cloudV = body + veins;
    float clouds = smoothstep(0.20 - 0.12 * cbias, 0.70, cloudV) * GAL_DUST; // lower thr -> MANY more clouds
    if (detail <= 0.0) return clamp(clouds * region, 0.0, 1.0);
    // rarer, MUCH darker dense cores / Bok globules: a finer independent warped field.
    vec2  cq = vec2(along * 0.8, bd) * 17.0 + seed * 3.1 + 20.0;
    vec2  cw = vec2(fbm(cq), fbm(cq + 2.7));
    float coreV = fbm(cq + 1.7 * cw)
                + (turb(cq * 2.4 + 4.0) - 0.5) * 0.24
                + (turb(cq * 6.0 + 9.0) - 0.5) * 0.14;
    float cores = smoothstep(0.44 - 0.14 * cbias, 0.78, coreV); // lower thr -> more dense cores
    // extra FINE cloudlets: a much higher-frequency warped field sprinkles many SMALL
    // clouds throughout, adding fine-scale texture on top of the larger structures.
    vec2  fq = vec2(along * 0.8, bd) * 24.0 + seed * 4.7 + 30.0;
    vec2  fw = vec2(fbm(fq), fbm(fq + 3.3));
    float fineV = fbm(fq + 1.6 * fw)
                + (turb(fq * 2.2 + 5.0) - 0.5) * 0.26
                + (turb(fq * 5.0 + 11.0) - 0.5) * 0.15;
    float fine  = smoothstep(0.40 - 0.12 * cbias, 0.72, fineV) * GAL_DUST;
    return clamp(mix(clouds, max(max(clouds, cores), fine), detail) * region, 0.0, 1.0);
}

// fine dark-dot stipple for the galactic fog. The diffuse band is the UNRESOLVED
// light of countless tiny stars, so a smooth haze reads as plain mist. Sprinkling
// many soft DARK specks (darker than the fog, NOT black) breaks it into a granular
// texture that reads as a dense stellar accumulation -- a galactic disk, not moya.
// Two incommensurate scales keep the speckle irregular and non-tiling. Returns a
// 0..1 darkening mask (0 = clear, 1 = darkest dot).
float galStipple(vec2 q){
    // low-frequency density field -> dots CLUSTER (dense patches & sparse gaps),
    // not a uniform sprinkle. High density lowers the per-cell threshold so far
    // more cells carry a dot there; sparse regions stay nearly clear.
    float dens = fbm(q * 6.0 + 13.7);
    float thr  = mix(0.78, 0.06, smoothstep(0.30, 0.72, dens)); // lower thresholds = more dots
    float s = 0.0;
    for (int i = 0; i < 2; i++){
        float fi    = float(i);
        float scale = mix(165.0, 275.0, fi);
        vec2  g  = q * scale;
        vec2  id = floor(g);
        vec2  off = (hash22(id + vec2(fi * 17.0 + 3.0, fi * 9.0 + 1.0)) - 0.5) * 0.6;
        float pres = step(thr, hash22(id + vec2(fi * 4.3 + 9.0, fi * 6.1 + 2.0)).y);
        vec2  rel  = (fract(g) - 0.5) - off;
        float br   = 0.55 + 0.45 * hash22(id + vec2(fi * 2.7 + 5.0, fi * 8.3 + 4.0)).x; // vary darkness
        s = max(s, pres * exp(-dot(rel, rel) / sq(0.15)) * br);  // small dots
    }
    return s;
}

// roll the edge-on BAND variant from the seed (frame-uniform; same in fieldStars and
// mainImage so stars and glow agree). FAR (2) is a separate independent roll, handled
// by the callers -- this only chooses between the two band looks:
//   0 = near edge-on band (the Milky Way overhead, the original look)
//   1 = mid edge-on spindle (a tapered band with pink HII knots)
float galTypeRoll(float seed){
    return step(1.0 - GAL_MID_PROB, hash11(seed * 0.911 + 21.0));  // 0 near, 1 mid
}

// pink/blue HII star-forming knots strung along an edge-on disk -- the coloured
// blobs that pepper the band in mid-distance galaxy photos, each with a bright
// WHITE core (the young cluster ionising the gas). Placed as at most TWO
// deterministic knots per galaxy (keyed off `seed`) so no more than two ever
// appear at once -- rebuilt in pr-space from the warped-midplane band basis
// (aD along, aN across; mO/mA/mF/mP describe the S-curve). Additive colour.
vec3 hiiKnots(vec2 p, vec2 aD, vec2 aN, float mO, float mA, float mF, float mP,
              float gcen, float bandW, float bulge, float seed){
    vec3 acc = vec3(0.0);
    for (int k = 0; k < 2; k++){
        float fk  = float(k);
        vec2  h1  = hash22(vec2(seed * 1.3 + fk * 17.0 + 3.0, seed * 0.7 + fk * 9.0 + 5.0));
        vec2  h2  = hash22(vec2(seed * 0.9 + fk * 11.0 + 7.0, seed * 1.7 + fk * 4.0 + 2.0));
        if (h1.x < 0.30) continue;                         // sometimes only one (or none)
        // position: spread along the band around the bulge, small offset off the
        // warped midplane. Rebuild the pr-space centre from the band basis.
        float aPos = gcen + (h1.y - 0.5) * bulge * 1.6;
        float nOff = (h2.x - 0.5) * bandW * 0.5;
        vec2  ctr  = aPos * aD + (mO + mA * sin(aPos * mF + mP) + nOff) * aN;
        vec2  rel  = p - ctr;
        float d2   = dot(rel, rel);
        // coloured halo: mostly pink/magenta HII, a rare bluish young cluster.
        vec3  col  = (h2.y < 0.72) ? vec3(0.95, 0.30, 0.52) : vec3(0.55, 0.45, 0.95);
        float bri  = 0.6 + 0.6 * h1.x;
        acc += col * exp(-d2 / sq(0.013)) * bri;           // soft coloured cloud
        acc += vec3(1.0) * exp(-d2 / sq(0.0045)) * bri * 1.3; // bright white core
    }
    return acc;
}

// FAR view: a complete inclined spiral galaxy (Andromeda-like) as a self-contained
// object floating in the field -- a bright warm bulge, a foreshortened disk with
// blue log-spiral arms and pink HII knots, curved dark dust lanes, and a couple of
// small satellite galaxies. Drawn over the ordinary field stars (which supply the
// surrounding sky). Additive colour; the dust lanes carve into the disk's own light.
// Returns the DIFFUSE body only (bulge, disk, arms, dust). The resolved STAR POINTS
// of the galaxy are drawn separately in fieldStars (galaxyStars), so they streak with
// the surrounding field during the warp instead of sitting still.
vec3 galaxyFar(vec2 p, float seed){
    // placement: out toward the EDGE of the frame (a small distant galaxy off to one
    // side), on a wide ring so it never sits near dead-centre. The x is stretched so
    // it favours the roomier left/right edges.
    float pang = hash11(seed * 0.37 + 2.0) * 6.2831;
    float prad = mix(0.34, 0.48, hash11(seed * 0.53 + 4.0));
    vec2  ctr  = prad * vec2(cos(pang) * 1.4, sin(pang));
    float ang = hash11(seed * 0.673 + 15.0) * 6.2831;      // major-axis orientation (own hash, full turn)
    float ca  = cos(ang), sa = sin(ang);
    mat2  rot = mat2(ca, -sa, sa, ca);                     // screen -> disk frame
    vec2  d   = rot * (p - ctr);
    // inclination (minor/major): now spans near EDGE-ON (a thin sliver) to near
    // FACE-ON (a broad round spiral), so the disk's facing is randomly tilted from
    // galaxy to galaxy instead of always the same flat ellipse.
    float incl = mix(0.16, 0.92, hash11(seed * 0.61 + 7.0));   // minor/major
    float sclR = mix(0.095, 0.130, hash11(seed * 0.71 + 9.0)); // overall size (1/10 -> a small, distant galaxy; same internal detail)
    vec2  disk = vec2(d.x, d.y / incl) / sclR;             // de-project to a circular disk
    float rr   = length(disk);
    float th   = atan(disk.y, disk.x);
    if (rr > 1.25) return vec3(0.0);   // outside the galaxy: skip the heavy noise entirely

    vec3 col = vec3(0.0);
    // ---- radial colour TEMPERATURE (Planck-like): cool old stars (red/gold) pile
    // in the bulge, hot young blue stars dominate the outer disk. This smooth warm
    // -> blue gradient tints every component below (density-wave references).
    float t01   = smoothstep(0.02, 0.52, rr);             // 0 cool centre -> 1 hot rim
    // --- BULGE: de Vaucouleurs law I ~ exp(-7.67 (R/Re)^1/4) -> a sharply peaked
    // core with far-reaching wings (more realistic than a gaussian/exponential),
    // slightly elongated along the major axis; a blown-out nucleus sits on top.
    float be    = length(vec2(disk.x, disk.y * 1.4));     // squash along minor -> elongated bulge
    float deV   = clamp(exp(-7.67 * (pow((be + 0.006) / 0.16, 0.25) - 1.0)), 0.0, 4.0);
    float core  = exp(-sq(rr / 0.045));
    col += vec3(1.00, 0.95, 0.84) * core * 1.9;           // nucleus
    col += vec3(1.00, 0.87, 0.62) * deV  * 0.30;          // warm bulge (old cool stars)
    // --- DISK: Freeman EXPONENTIAL thin disk with a soft outer cutoff.
    float diskEnv = exp(-rr / 0.26) * smoothstep(0.78, 0.34, rr);
    float armGate = smoothstep(0.05, 0.15, rr);           // no arms inside the bulge (log() blows up)
    col += mix(vec3(0.30, 0.38, 0.60), vec3(0.34, 0.44, 0.74), t01) * diskEnv * 0.24;
    // --- SPIRAL ARMS (density-wave flavour): a 2-arm log spiral (constant pitch =
    // the density-wave arm shape). The two arms are made UNEQUAL and gently
    // FEATHERED by low-frequency noise, and the ridge SHARPENS inward / broadens
    // outward -- that asymmetry + width gradient is what separates a real disk from
    // a clean CG sinusoid (no discrete stippled knots on top).
    float wind  = mix(3.4, 5.2, hash11(seed * 0.83 + 3.0));
    float spin  = step(0.5, hash11(seed * 0.91 + 1.0)) * 2.0 - 1.0;   // CW / CCW
    // DOMAIN-WARP the disk coordinate BEFORE forming the spiral, so the arm
    // centrelines bend, branch and BREAK -- flocculent arms, not a clean two-fold
    // CG log-spiral arc. Two octaves of flow noise (the finer fed by the coarser)
    // displace the angle/radius that the log-spiral is built from.
    vec2  wq  = disk * 2.0 + seed * 1.7;
    vec2  wc  = vec2(fbm(wq), fbm(wq + 5.3));                         // coarse: big lazy sweeps
    vec2  wm  = vec2(fbm(disk * 4.2 + seed * 2.9 + 1.6 * wc),
                     fbm(disk * 4.2 + seed * 2.9 + 1.6 * wc + 3.1));  // medium wander
    vec2  wf  = vec2(fbm(disk * 8.6 + seed * 3.7 + 1.2 * wm),
                     fbm(disk * 8.6 + seed * 3.7 + 1.2 * wm + 2.4));  // fine wiggle
    // stronger, multi-scale displacement -> the arms undulate irregularly (kinks &
    // wobbles at several scales) instead of tracing a smooth, predictable curve.
    // SCALE the warp by radius: a fixed displacement near the core is huge relative
    // to the tiny coords there and swings atan() wildly (inner arms go squiggly), so
    // ramp the warp from ZERO in the bulge to full out in the disk -- inner arms stay
    // tight and clean, only the outer arms wander (which is how real disks look).
    float wAmp = smoothstep(0.05, 0.34, rr);
    vec2  dw  = disk + (0.30 * (wc - 0.5) + 0.14 * (wm - 0.5) + 0.06 * (wf - 0.5)) * wAmp;
    float thw = atan(dw.y, dw.x);
    float lrw = log(max(length(dw), 0.03));
    float phase = thw * spin - wind * lrw;                            // warped spiral phase
    float sharp = mix(4.0, 1.6, smoothstep(0.10, 0.60, rr));          // narrow in, broad out
    float feath = fbm(disk * 4.0 + seed * 1.3);                       // amplitude feathering
    float a1    = pow(0.5 + 0.5 * cos(phase),           sharp);       // arm 1
    float a2    = pow(0.5 + 0.5 * cos(phase + 3.14159), sharp);       // arm 2 (opposite)
    float arm   = a1 * mix(0.80, 1.05, feath) + a2 * mix(0.35, 0.85, feath); // arm 2 weaker
    // break the ridge into spurs, feathers and gaps -- ridged turbulence for the
    // filamentary spurs, and a large flocculent patch mask so no arm is a smooth
    // continuous arc (this is what separates a real disk from a CG sinusoid).
    arm *= mix(0.45, 1.30, clamp(turb(disk * 9.0 + seed * 4.4), 0.0, 1.0));
    arm *= smoothstep(0.08, 0.60, fbm(disk * 2.6 + seed * 3.1) + 0.22);
    vec3  armCol= mix(vec3(0.50, 0.64, 1.00), vec3(0.82, 0.87, 1.00), feath);
    col += armCol * arm * diskEnv * armGate * 0.85;
    // --- DUST as REDDENING absorption (not flat darkening): interstellar dust
    // extinguishes BLUE far more than red, so light behind it goes warm/brown -- the
    // single biggest realism cue (SpaceEngine's absorption model). Applied per
    // channel as exp(-tau*k) with k_blue > k_green > k_red.
    //   The dust ALWAYS traces the INNER edge of the spiral arms (offset phase), so
    // every dark lane lies ON the disk plane and curves with the arms -- NOT a
    // straight stripe floating across the sky. The NEAR half of the disk (disk.y>0)
    // shows its dust more strongly (foreground dust in the line of sight); that
    // asymmetry alone gives the inclined-disk / Andromeda dust-lane look, correctly
    // aligned to the plane.
    float dArm  = pow(0.5 + 0.5 * cos(phase           + 0.8), 2.0) * 0.55
                + pow(0.5 + 0.5 * cos(phase + 3.14159 + 0.8), 2.0) * 0.55;
    float dustRing = smoothstep(0.66, 0.10, rr) * smoothstep(0.055, 0.13, rr);
    float nearBias = 1.0 + 1.7 * smoothstep(-0.04, 0.26, disk.y);   // near half darker/redder
    float tau   = dArm * dustRing * nearBias;
    // thin BLACK gas filaments running ALONG the arms: a sharp (high-power) ridge on
    // the arm's inner edge -> distinct dark line-shaped lanes threading the disk,
    // curving with the spiral. Wobbled by the feathering noise so they are not clean
    // arcs. They add strong extinction (near-black), not just reddening.
    // thin dark GAS CLOUDS running ALONG the arms: a SHARP ridge on the arm's inner
    // edge (traces the warped spiral) BROKEN into discrete clumps by cloud noise, so
    // it reads as strings of black gas clouds threading the arms -- not a clean arc.
    float lw    = 0.55 + 0.30 * (feath - 0.5);             // per-place phase wobble
    float f1    = pow(0.5 + 0.5 * cos(phase           + lw), 11.0);  // thinner ridge
    float f2    = pow(0.5 + 0.5 * cos(phase + 3.14159 + lw), 11.0);
    float armLane = f1 + f2;                                // thin lane hugging the arms
    float clumpL  = smoothstep(0.30, 0.78, fbm(disk *  7.0 + seed * 6.1)); // break into clumps
    float fineL   = smoothstep(0.46, 0.90, turb(disk * 17.0 + seed * 7.3)); // fine sub-clouds
    float darkLine = armLane * (0.22 + 1.20 * clumpL) * (0.45 + 0.95 * fineL)
                   * dustRing * nearBias;
    tau  += darkLine * 2.6;                                 // stronger reddening column
    vec3 ext = exp(-tau * vec3(1.35, 0.95, 0.55))          // reddening (blue absorbed most)
             * (1.0 - 0.72 * clamp(darkLine, 0.0, 1.0));   // near-BLACK gas clouds on the lanes
    col   *= ext;                                          // diffuse body
    return col;
}

// faint GLOW that streams radially OUTWARD from the galaxy during the warp. Because
// the galaxy has real size, the tail is a soft BAND (a ribbon ~the galaxy's width),
// not a thin line: a blob covering the galaxy footprint whose OUTWARD side draws out
// into a band of length L. Anchored at the galaxy centre `gc` (pr-space), so it never
// translates. Additive colour; L = 0 gives nothing (cruise).
vec3 galaxyGlow(vec2 p, vec2 gc, float L){
    if (L < 1e-3) return vec3(0.0);
    vec2  gdir = normalize(gc + vec2(1e-5));               // outward radial at the galaxy
    vec2  rel  = p - gc;
    float alg  = dot(rel, gdir);                           // + = outward of the galaxy
    float peg  = dot(rel, vec2(-gdir.y, gdir.x));          // across the radial
    float sz   = 0.025;                                    // band half-width (tighter, less blur)
    float alongP = (alg >= 0.0) ? exp(-alg / L)            // OUTWARD: draw out into a band over L
                                : exp(-sq(alg / sz));       // INWARD: cover the galaxy footprint
    float prof = alongP * exp(-sq(peg / sz));              // soft band across
    return vec3(0.55, 0.63, 0.85) * prof;                  // soft cool white
}

// resolved STARS of the far galaxy. Drawn IN the field (rdir/el/zk), so they streak
// with every other star during the warp -- they fly outward into tails instead of
// sitting still. `amt` (0..1) gates them to the disk's surface brightness; brighter
// and sparser than the dim band carpet.
vec3 galaxyStars(vec2 c, float scale, float so, vec2 rdir, float el, float zk, float amt, float gain){
    if (amt < 0.01) return vec3(0.0);
    vec2  g  = c * scale;
    vec2  id = floor(g);
    vec2  f  = fract(g) - 0.5;
    float present = step(1.0 - amt, hash22(id + vec2(so + 1.0, so * 1.3 + 2.0)).x);
    if (present < 0.5) return vec3(0.0);
    vec2  off = (hash22(id + vec2(so + 5.0, so * 0.7 + 9.0)) - 0.5) * 0.9;
    vec2  rel = f - off;
    float al  = dot(rel, rdir);                            // along the radial
    float pe  = dot(rel, vec2(-rdir.y, rdir.x));           // across it
    float rad = STAR_PX * scale / zk;                      // constant screen width; streaks via el
    float d2  = sq(pe / max(rad, 1e-4)) + sq(al / max(rad * el, 1e-4));
    float ch  = hash22(id + vec2(so + 23.0, so * 0.9 + 7.0)).x;
    float h   = hash22(id + vec2(so + 3.0, so * 0.5 + 4.0)).y;
    // heavy-tailed magnitude: a power law so the VAST majority are faint and only a
    // few blaze -> a real stellar spread, not a uniform sheet of equal-bright dots.
    float br  = 0.03 + 2.0 * pow(h, 2.6);
    return starColor(ch) * br * exp(-d2) * gain;
}

// Parameters shared by every radial sample and the diffuse band.
struct GalaxyBand {
    vec2 normal;
    vec2 direction;
    float offset;
    float curveAmp;
    float curveFreq;
    float curvePhase;
    float centre;
    float enabled;
};

float bandDistance(vec2 p, GalaxyBand band){
    return dot(p, band.normal) - band.offset
         - band.curveAmp * sin(dot(p, band.direction) * band.curveFreq + band.curvePhase);
}

float sampleBandDust(vec2 p, float seed, float detail, GalaxyBand band){
    return galDust(p, dot(p, band.direction), bandDistance(p, band), band.centre, seed, detail);
}

vec3 fieldStars(vec2 c, float seed, vec2 rdir, float el, float zk, float warp,
                mat2 invSR, float crossAmt, float sampledDust, GalaxyBand band, float farOn, float nebOn){
    vec2 gD = band.direction;
    float bd = bandDistance(c, band);
    float gcen = band.centre;
    float galOn = band.enabled;
    // band star concentration: a COMPACT bulge core (galDen reveals faint stars there).
    float galDen = 1.0;
    float conc = 0.0, clump = 0.0;
    if (galOn > 0.0){
        conc  = exp(-(sq(bd / (GAL_WIDTH * 0.5))
                    + sq((dot(c, gD) - gcen) / (GAL_BULGE * 0.55))));
        clump = smoothstep(0.32, 0.80, fbm(c * 5.0 + seed * 2.3));
        galDen = 1.0 + GAL_DENS * conc * conc * (0.3 + 0.7 * clump);
    }

    // distant suns -- FIXED positions. During warp they stretch in place
    // (the radial sampling does it); they never fly past or vanish.
    vec3 col = cellLayer(c,  7.0 * DENS, seed + 1.0, 2.4, 0.65, rdir, el, zk, galDen, invSR, crossAmt)
             + cellLayer(c, 15.0 * DENS, seed + 2.0, 3.2, 0.45, rdir, el, zk, galDen, invSR, crossAmt)
             + cellLayer(c, 35.0 * DENS, seed + 3.0, 4.0, 0.33, rdir, el, zk, galDen, invSR, crossAmt);
    // fainter, more numerous suns, revealed by the jump's light-stretch
    float rev = mix(REVEAL, 1.0, warp);
    col += ( cellLayer(c, 62.0, seed + 11.0, 3.0, 0.50, rdir, el, zk, galDen, invSR, crossAmt)
           + cellLayer(c,105.0, seed + 12.0, 3.6, 0.40, rdir, el, zk, galDen, invSR, crossAmt)
           + cellLayer(c,200.0, seed + 13.0, 4.0, 0.32, rdir, el, zk, galDen, invSR, crossAmt) ) * rev;
    // dim star carpet + dust occlusion, same galOn gate. The carpet sits IN FRONT of
    // itself-occluding dust but BEHIND the resolved field stars already in `col`.
    if (galOn > 0.0){
        float dark = sampledDust;
        float carpetVis = 1.0 - smoothstep(0.05, 0.40, dark);
        // Opaque dust completely hides all six carpet layers. Test their shared
        // visibility before generating any of their hashed stars.
        if (carpetVis > 0.0){
            float gdAmt = clamp(conc * conc * (0.12 + 0.88 * clump), 0.0, 0.95);
            vec3 carpet = galGrainStars(c, 318.0 * DENS, seed + 71.0, rdir, el, zk, gdAmt)
                        + galGrainStars(c, 588.0 * DENS, seed + 72.0, rdir, el, zk, gdAmt);
            carpet += ( galGrainStars(c, 250.0 * DENS, seed + 73.0, rdir, el, zk, gdAmt)
                      + galGrainStars(c, 432.0 * DENS, seed + 74.0, rdir, el, zk, gdAmt)
                      + galGrainStars(c, 712.0 * DENS, seed + 75.0, rdir, el, zk, gdAmt) ) * 1.2;
            float brAmt = clamp(conc * conc * (0.06 + 0.30 * clump), 0.0, 0.35);
            carpet += galGrainStars(c, 110.0 * DENS, seed + 81.0, rdir, el, zk, brAmt) * 2.8;
            col += carpet * carpetVis;
        }
        // dense, bright, COLOURED star clouds along the disk -- the SAME dustStars and
        // SAME gating the band glow used, but drawn HERE so they STREAK with the field
        // (rdir/el/zk) instead of sitting still. Added SEPARATELY (not carpet-occluded);
        // the mainImage dust silhouette darkens them just as before. Identical at rest.
        float along  = dot(c, gD);
        float gband  = exp(-bd * bd / sq(GAL_WIDTH * 1.9))
                     + 0.35 * exp(-bd * bd / sq(GAL_WIDTH * 3.4));
        float gbul   = exp(-sq((along - gcen) / GAL_BULGE));
        float aFade  = mix(0.40, 1.0, exp(-sq((along - gcen) / (GAL_BULGE * 2.2))));
        float diskF  = gband * aFade;
        float clAmt  = clamp(0.06 + 0.36 * smoothstep(0.08, 0.9, diskF), 0.0, 0.46); // fewer points
        float clBoost= 1.0 + 1.3 * gbul * smoothstep(0.02, 0.30, dark);
        // brightness falls off toward the OUTSIDE (both across the band and toward the
        // ends): bright knots only near the bulge core, dim points out in the disk.
        float bprox  = mix(0.12, 1.0, smoothstep(0.03, 0.80, diskF));
        col += ( dustStars(c, 130.0 * DENS, seed + 51.0, rdir, el, zk, clAmt, 1.6 * clBoost)
               + dustStars(c, 225.0 * DENS, seed + 52.0, rdir, el, zk, clAmt, 1.3 * clBoost) )
               * bprox;
    }
    // LATE WARP: a perspective (1/r^2) field packs dense stars + tails into
    // the centre. Absent in cruise (no centre haze); ramps in for the finale.
    float late = smoothstep(0.25, 0.75, warp);
    if (late > 0.001){
        col += ( polarLayer(c, 200.0, 26.0, seed + 21.0, 2.4, 0.85)
               + polarLayer(c, 200.0, 40.0, seed + 22.0, 2.8, 0.60) ) * late;
    }

    // embedded nebula stars -- ONLY in nebula regions, ONLY where the gas is
    // thick (sparse, in the dense cores). Part of the field, so they streak
    // into tails during the jump exactly like the rest of the stars.
    if (nebOn > 0.5){
        float nhp  = hash11(seed * 0.37 + 3.0);
        vec3  tint = mix(vec3(0.66, 0.14, 0.18), vec3(0.60, 0.11, 0.28), nhp);
        col += nebStarLayer(c, 8.0 * DENS, seed + 60.0, seed, tint, rdir, el, zk);
    }

    // FAR galaxy: its resolved stars live IN the field, so they streak with every
    // other star during the warp (fly outward into tails, never sit still). Placement
    // matches galaxyFar and the mainImage far branch; a cheap density proxy (bulge +
    // disk envelope, no arm noise) gates them to the disk shape.
    if (farOn > 0.5){
        float fpang = hash11(seed * 0.37 + 2.0) * 6.2831;
        float fprad = mix(0.34, 0.48, hash11(seed * 0.53 + 4.0));
        vec2  fctr  = fprad * vec2(cos(fpang) * 1.4, sin(fpang));
        float fang  = hash11(seed * 0.673 + 15.0) * 6.2831;
        float fca = cos(fang), fsa = sin(fang);
        vec2  fd    = mat2(fca, -fsa, fsa, fca) * (c - fctr);
        float fincl = mix(0.16, 0.92, hash11(seed * 0.61 + 7.0));
        float fscl  = mix(0.095, 0.130, hash11(seed * 0.71 + 9.0));
        vec2  fdisk = vec2(fd.x, fd.y / fincl) / fscl;
        float frr   = length(fdisk);
        if (frr < 1.2){
            float fdev = clamp(exp(-7.67 * (pow((frr + 0.02) / 0.30, 0.25) - 1.0)), 0.0, 3.0);
            float fenv = exp(-frr / 0.26) * smoothstep(0.80, 0.34, frr);
            // little bulge weight + a hole in the very core: the dense central pile is
            // what left a bright spot behind during the warp (its stars' fixed inner
            // ends). The core is now carried by the DIFFUSE bulge, which dissolves.
            float famt = clamp(fdev * 0.15 + fenv * 0.85, 0.0, 1.0)
                       * smoothstep(0.03, 0.14, frr);
            col += galaxyStars(c, 120.0 * DENS, seed + 91.0, rdir, el, zk, famt, 0.30)
                 + galaxyStars(c, 205.0 * DENS, seed + 92.0, rdir, el, zk, famt, 0.26)
                 + galaxyStars(c,  62.0 * DENS, seed + 93.0, rdir, el, zk, famt, 0.75);
        }
    }
    return col;
}

// ---- a single diffraction spike (a bidirectional line): extends along dir, thin
//  across (thin), exponential falloff of length len. Stack several for a cross
//  (0/90) or a 6-point star (0/60/120).
float spikeArm(vec2 ds, vec2 dir, float thin, float len){
    float al = dot(ds, dir);
    float pe = dot(ds, vec2(-dir.y, dir.x));
    return exp(-sq(pe) / sq(thin)) * exp(-abs(al) / max(len, 1e-4));
}

// ---- a few extra-bright nearby suns, rendered like real stars
//  Cruise: hot white core + airy glow + diffraction spikes (per-star variant:
//  4-point cross OR 6-point every 60 deg), tinted by colour. Warp: it streaks
//  with the field (no spikes).
vec3 heroStars(vec2 p, float zLo, float zHi, float warp, float seed,
               mat2 invSR, mat2 SR, float spikeGrow, float still, float aspect){
    vec3 col = vec3(0.0);
    // hero-star warp timing (a separate system from the blaze sun):
    //   entry = a whip that completes its streak in ~0.5s; exit = appears in the
    //   final stretch (earlier than the blaze sun).
    float hAppear = 1.0;            // static visibility in exit/cruise
    float hEnv = 0.0, hWhip = 1.0;  // entry streak: brightness & head extension
    float hConv = 0.0;              // length of the short exit converging tail (z units)
    bool  hEntry = false;
    if (WARP_INTERVAL > 0.0){
        float ph = mod(iTime, CYCLE);
        if (ph >= JUMP_T && ph < PEAK_T){
            hEntry  = true;
            float te = ph - JUMP_T;
            hEnv    = exp(-te * HERO_FLASH);        // gone in ~0.5s
            hWhip   = 1.0 + te * HERO_WHIP;         // streak head flies outward
            hAppear = 0.0;                          // hide the static render during entry
        } else if (ph >= PEAK_T){
            float ex = (ph - PEAK_T) / (EXIT_T - PEAK_T);
            // appears at HERO_EXIT. The tail (converging trail) completes in ~0.5s,
            // like the entry whip.
            float ta = (ex - HERO_EXIT) * (EXIT_T - PEAK_T);   // seconds since appearance
            if (ta > 0.0){
                float k = clamp(ta / 0.5, 0.0, 1.0);           // 0->1 over 0.5s
                hAppear = smoothstep(0.0, 0.2, k);             // eases in
                hConv   = (1.0 - k) * HERO_CONV;               // converges to a point in 0.5s
            } else {
                hAppear = 0.0;                                 // not yet appeared
            }
        }
    }
    // count: often a single bright sun, sometimes none; two is uncommon, three never
    float hn = hash11(seed * 1.93 + 7.7);
    int n = (hn < 0.48) ? 0
          : (hn < 0.93) ? 1 : 2;
    for (int i = 0; i < HERO_MAX; i++){
        if (i >= n) break;
        float fi  = float(i) + 1.0;
        // pick an ON-SCREEN position (screen/ps coords), randomised per sun and
        // per jump, then rotate into the field's (pr) space. Keeping it on
        // screen is why a present sun is actually visible.
        // position: the seed advances in arithmetic steps, so a hash of a value
        // LINEAR in seed traces a line -> patterned positions. Scramble with hash11
        // (a strong 1D hash) first, per-axis, to scatter them.
        vec2  hpos = (vec2(hash11(seed * 2.17 + fi * 11.3 + 0.5),
                           hash11(seed * 3.79 + fi *  5.7 + 2.0)) - 0.5)
                     * vec2(aspect, 1.0) * 0.92;
        vec2  P   = SR * hpos;
        float mag = mix(0.6, 1.0, hash11(fi * 6.6 + seed * 2.1));
        vec3  c   = starColor(hash11(fi * 7.1 + seed));

        // gentle fade if right at the screen edge (so a cross arm never peeks
        // in from just outside)
        float ax   = aspect * 0.5;
        float vis  = (1.0 - smoothstep(ax - 0.05, ax + 0.02, abs(hpos.x)))
                   * (1.0 - smoothstep(0.45,     0.52,      abs(hpos.y)));

        // warp start: a streak that completes in 0.5s (segment [P, P*hWhip] flies
        // outward while fading)
        if (hEntry){
            vec2  head = P * hWhip, tail = P;
            vec2  ab = head - tail, ap = p - tail;
            float t  = clamp(dot(ap, ab) / max(dot(ab, ab), 1e-9), 0.0, 1.0);
            vec2  e  = ap - ab * t;
            col += c * mag * exp(-dot(e, e) / sq(0.0013)) * hEnv * vis;
        }

        // warp end: a quite short converging tail. It extends inward from P by
        // hConv and converges to a point on arrival (not the long trail other
        // stars converge from).
        if (hConv > 0.0001){
            vec2  tailp = P * (1.0 - hConv), chead = P;
            vec2  cab = chead - tailp, cap = p - tailp;
            float ct  = clamp(dot(cap, cab) / max(dot(cab, cab), 1e-9), 0.0, 1.0);
            vec2  ce  = cap - cab * ct;
            // vary thickness along ct: thick at the star (ct=1), thin at the far end (ct=0)
            float cw  = mix(0.0004, 0.0013, ct);
            col += c * mag * exp(-dot(ce, ce) / sq(cw)) * hAppear * vis;
        }

        // cruise: a realistic bright star at its resting position
        vec2  d  = p - P;
        float r2 = dot(d, d);
        float core  = exp(-r2 / sq(0.0026));
        float halo  = exp(-r2 / sq(0.020)) * 0.18;
        // diffraction spikes are a CAMERA artifact -> keep them aligned to
        // the screen axes (undo the per-jump field rotation). Their length
        // EXTENDS gradually after arrival (spikeGrow 0 -> 1).
        vec2  ds = invSR * d;
        // spike length varies per star, with 0.055 as the UPPER bound (some suns get
        // shorter rays). Random factor rolled per hero index.
        float sLenR = mix(0.45, 1.0, hash11(fi * 4.3 + seed * 2.7 + 5.0));
        float sl = 0.055 * spikeGrow * sLenR;              // spike reach grows in
        float thin = 0.0015;
        // spike variant, rolled PER-SKY (seed only, NOT per star) so all hero suns in
        // a sky share ONE type: 0 = 4-point cross (0/90 deg), 1 = 6-point (0/60/120).
        float six = step(0.5, hash11(seed * 1.4 + 3.0));
        float cross = spikeArm(ds, vec2( 1.0, 0.0),       thin, sl)
                    + spikeArm(ds, vec2( 0.0, 1.0),       thin, sl);
        float hex   = spikeArm(ds, vec2( 1.0, 0.0),       thin, sl)
                    + spikeArm(ds, vec2( 0.5, 0.8660254), thin, sl)
                    + spikeArm(ds, vec2(-0.5, 0.8660254), thin, sl);
        float spikes = mix(cross, hex, six) * 0.45 * spikeGrow;
        col += (vec3(core) + c * (halo + spikes)) * mag * hAppear * vis;
    }
    return col * HERO_GAIN;
}

// ---- lens-flare ghost: a soft disc on the line from the sun through screen centre.
//  A soft disc + a thin ring (the aperture-blade edge) reproduce the coloured blobs
//  in the photo.
float flareGhost(vec2 p, vec2 gp, float rad){
    float gr   = length(p - gp);
    float disc = exp(-sq(gr) / sq(rad));
    float ring = smoothstep(rad * 1.7, rad * 1.25, gr) * smoothstep(rad * 0.85, rad * 1.25, gr);
    return disc * 0.7 + ring * 0.5;
}

// ---- one sunburst layer: N rays. Brightness and length are hashed independently
//  per spoke index, breaking the regular symmetry (uneven radiance). Stacking
//  several layers at incommensurate frequencies/phases/seeds gives the messy burst
//  seen in the photo.
vec3 burstLayer(float ang, float rr, float reach, float N, float sharp, float so){
    float a    = ang * 0.1591549 + 0.5;                 // 0..1 (/2pi)
    float idx  = floor(a * N);                          // ray index for this direction
    // jitter each ray's angular position a little (break the regular even spacing)
    float jit  = (hash11(idx * 6.1 + so + 41.0) - 0.5) * 0.6;
    float sp   = fract(a * N) - 0.5 - jit;              // lateral position within the ray (-0.5..0.5)
    float hb   = hash11(idx + so);                      // per-ray brightness
    float hl   = hash11(idx * 1.7 + so + 3.3);          // per-ray length
    float ht   = hash11(idx * 3.1 + so + 15.0);         // per-ray thickness
    float hp   = hash11(idx * 2.3 + so + 9.0);          // per-ray flicker phase
    // vary thickness widely per ray (larger sharp = thinner needle)
    float sharpV = sharp * mix(0.45, 2.6, ht);
    // slow flicker (per-ray speed & phase differ) -- a very gentle shimmer
    float fl   = 0.55 + 0.45 * sin(iTime * (0.28 + 0.5 * hp) + hp * 6.2831);
    // vary length widely: smoothstep pushes toward the extremes (very short/long
    // needles) and thins out mid lengths for high-contrast unevenness. Plus a slow
    // time-based stretch.
    float hls  = smoothstep(0.0, 1.0, hl);
    float len  = reach * mix(0.06, 1.0, hls) * (0.75 + 0.5 * fl);
    // randomly extend a small fraction of rays (~28%) to about 1.5x length
    len *= 1.0 + 0.5 * step(0.72, hash11(idx * 5.3 + so + 31.0));
    float edge = max(0.0, 1.0 - abs(sp) * 2.0);         // angular profile 0..1
    // core: terminates at len*0.7 -> per-ray length differences are clearly visible.
    // The tip is rounded with a wide-shoulder roll-off, dropping the exp needle
    // taper (the sharp point).
    float ct   = rr / max(len * 0.7, 1e-4);
    float core = pow(edge, sharpV) * (1.0 - smoothstep(0.45, 1.0, ct));
    // surrounding glow: wider angularly, and a larger radial blur. It terminates
    // proportional to len, so longer rays get a longer glow (keeps length variety).
    float gt   = rr / max(len * 1.5, 1e-4);
    // vary band thickness (hg) and edge softness (hs) per ray. Mix a crisp band
    // (pow -- sharp edge) with a soft, diffuse band (gaussian -- soft edge) by hs,
    // so crisp and blurry bands coexist.
    float hg   = hash11(idx * 7.9 + so + 53.0);         // thickness
    float hs   = hash11(idx * 9.3 + so + 67.0);         // softness (0=crisp, 1=diffuse)
    float glowExp = sharpV * mix(0.12, 0.42, hg);
    float wsoft   = mix(0.16, 0.36, hg);                // angular width of the soft band (tied to thickness)
    float aCrisp  = pow(edge, glowExp);                 // sharp edge
    float aSoft   = exp(-sp * sp / (wsoft * wsoft));    // soft, spreading edge
    float glow = mix(aCrisp, aSoft, hs) * (1.0 - smoothstep(0.1, 1.0, gt)) * 0.42;
    float inten = (core + glow) * mix(0.25, 1.0, hb) * fl;
    // per-ray colour: some rays go blue, others stay white (the chromatic spread
    // in the photo). hc is polarized so blue and white rays clearly coexist.
    float hc   = hash11(idx * 4.7 + so + 21.0);
    vec3  col  = mix(vec3(1.0, 0.99, 0.97), vec3(0.42, 0.66, 1.0), smoothstep(0.45, 0.78, hc));
    return col * inten;
}

// ---- a very rare close sun: a blown-out core + a wide bloom + countless thin
//  rays radiating in all directions (a radial sunburst) + lens-flare ghosts.
//  Overwhelmingly bright, like the Sun seen from the ISS. Absent from most
//  destinations; rarely a single one appears, at the screen periphery (not the
//  centre). Being the nearest, its warp handling differs from other stars:
//    * warp start (entry): as something that whips past instantly, it flings a
//      brilliant streak outward for a moment, then stops drawing (no static burst).
//    * warp end (exit): appears as an "expanding point" and ramps its light
//      effects (bloom/halo/sunburst/ghosts) up as it grows. Reaches full form on
//      arrival and connects smoothly into the cruise static render.
vec3 blazeSun(vec2 p, float seed, mat2 invSR, mat2 SR, float aspect){
    if (hash11(seed * 2.71 + 13.0) > BLAZE_PROB) return vec3(0.0);  // absent on most

    // placement: avoid the centre, put it on a ring near the screen edge (random
    // angle, edge-weighted radius).
    float ha   = hash22(vec2(seed * 1.31 + 3.7, seed * 0.83 + 9.1)).x * 6.2831;
    float hr   = mix(BLAZE_RING, 0.46, hash22(vec2(seed * 0.61 + 5.2, seed * 1.07 + 2.4)).x);
    vec2  hpos = vec2(cos(ha) * aspect, sin(ha)) * hr;
    vec2  P    = SR * hpos;
    vec3  c    = vec3(0.80, 0.90, 1.0);                 // cool white for the streak

    // fade near the screen edge
    float ax  = aspect * 0.5;
    float vis = (1.0 - smoothstep(ax - 0.05, ax + 0.04, abs(hpos.x)))
              * (1.0 - smoothstep(0.47, 0.54, abs(hpos.y)));

    // ---- derive the warp phase and split into three behaviours ----
    float sizeScale = 1.0, fxScale = 1.0, appear = 1.0; // cruise defaults (full form)
    vec3  col = vec3(0.0);

    if (WARP_INTERVAL > 0.0){
        float ph = mod(iTime, CYCLE);
        if (ph >= JUMP_T && ph < PEAK_T){
            // === warp start: a brief brilliant streak. No static render ===
            float te  = ph - JUMP_T;                    // seconds since entry began
            float env = exp(-te * BLAZE_FLASH);         // rises instantly, fades at once
            float bz  = 1.0 + te * BLAZE_WHIP;          // streak head flies outward fast
            vec2  head = P * bz, tail = P;
            vec2  ab = head - tail, ap = p - tail;
            float t  = clamp(dot(ap, ab) / max(dot(ab, ab), 1e-9), 0.0, 1.0);
            vec2  e  = ap - ab * t;
            float streak = exp(-dot(e, e) / sq(0.0015));   // brilliant core (thinner)
            float sglow  = exp(-dot(e, e) / sq(0.005));    // soft glow (thinner)
            col += c * (streak * 1.3 + sglow * 0.45) * env * BLAZE_GAIN * vis;
            return col;                                 // entry ends here
        } else if (ph >= PEAK_T){
            // === warp end: appears just before the other stars converge to points
            //     (the late part of exit). Comes in as an expanding point, ramps
            //     its light effects up, and reaches full form on arrival ===
            float ex  = (ph - PEAK_T) / (EXIT_T - PEAK_T);  // 0..1 (1 on arrival)
            float a   = smoothstep(0.72, 1.0, ex);          // only the late stretch ramps 0->1
            appear    = smoothstep(0.0, 0.15, a);           // the point eases in
            sizeScale = mix(0.12, 1.0, smoothstep(0.0, 0.9, a)); // the point expands
            fxScale   = smoothstep(0.2, 1.0, a);            // effects strengthen as it grows
        }
        // otherwise (ph < JUMP_T) it's cruise -> defaults (1,1,1), full form
    }

    // ---- the static/expanding body (cruise and exit both pass here; scale sets the degree) ----
    vec2  d     = p - P;
    float r2    = dot(d, d);
    float rr    = length(d);
    // breathe the central disc slowly (never fully static). While expanding, sizeScale grows it as a point.
    float pulse = 1.0 + 0.14 * sin(iTime * 0.5 + seed * 1.3);
    float cz    = 0.0021 * pulse * sizeScale;            // core (point) size
    float core  = exp(-r2 / sq(cz));
    float bloom = exp(-r2 / sq(BLAZE_BLOOM * pulse * mix(0.4, 1.0, fxScale)));
    float glow  = exp(-rr / (0.07 * mix(0.35, 1.0, fxScale)));

    // radial sunburst. reach scales with fxScale, so the rays grow as it expands.
    vec2  ds  = invSR * d;
    float ang = atan(ds.y, ds.x);
    float reach = BLAZE_SPIKE * fxScale;
    vec3  rays = burstLayer(ang,        rr, reach,        19.0, 2.2, seed +  1.0) * 1.00
               + burstLayer(ang + 0.21, rr, reach * 0.65, 31.0, 3.2, seed +  7.0) * 0.55
               + burstLayer(ang + 0.55, rr, reach * 1.35, 11.0, 1.6, seed + 19.0) * 0.70;

    vec3  bloomC = vec3(1.0, 0.98, 0.94);               // central glare is white
    vec3  glowC  = vec3(0.60, 0.77, 1.0);               // outer halo is blue

    col += (vec3(core) * BLAZE_GAIN
          + bloomC * bloom * BLAZE_GAIN * 0.13 * fxScale
          + glowC  * glow  * 0.7 * fxScale
          + rays   * BLAZE_GAIN * 0.14) * appear * vis;

    // lens-flare ghosts (these also ramp up with fxScale as it expands)
    if (BLAZE_FLARE > 0.001){
        vec3 g = vec3(0.0);
        g += vec3(0.22, 0.55, 0.32) * flareGhost(p, P *  0.74, 0.014);  // green
        g += vec3(0.55, 0.48, 0.18) * flareGhost(p, P *  0.46, 0.010);  // gold
        g += vec3(0.20, 0.45, 0.30) * flareGhost(p, P *  0.18, 0.022);  // green (large)
        g += vec3(0.50, 0.30, 0.20) * flareGhost(p, P * -0.10, 0.013);  // orange
        g += vec3(0.15, 0.30, 0.55) * flareGhost(p, P * -0.34, 0.028);  // blue
        g += vec3(0.45, 0.20, 0.42) * flareGhost(p, P * -0.58, 0.016);  // purple
        g += vec3(0.20, 0.42, 0.55) * flareGhost(p, P * -0.82, 0.020);  // blue
        g += vec3(0.42, 0.36, 0.20) * flareGhost(p, P * -1.06, 0.012);  // gold (small)
        col += g * BLAZE_FLARE * fxScale * appear * vis;
    }
    return col;
}

// ---- rare region: a nebula. Two styles (rolled per destination) ------------
//  Shared base: a two-octave DOMAIN WARP feeds multi-scale fractal structure
//  (smooth body + ridged filaments + fine wisps), and a warped dust field carves
//  filamentary dark lanes that also dim the stars behind (returned in `ext`).
//   * style 0 -- generic EMISSION nebula filling the sky: H-alpha red main body,
//     S-II deep-red outskirts, O-III teal only in the hottest cores, a faint blue
//     reflection haze, near-white knots. Palette varies per region.
//   * style 1 -- ORION (M42)-like: a LOCALISED object in the starfield (not a sky
//     fill) -- a bright teal-green core (the Trapezium), pink/magenta wings, a
//     blue reflection lobe (Running-Man flavour), with dark dust intruding on the
//     core. The glow concentrates around the core; gas/dust fade to clear outside.
vec3 nebula(vec2 p, float seed, float style, float grow, float stretch, float fly, float coreTrail, out float ext){
    // M42 style works in a LOCAL frame around the core so the whole object stays
    // compact (about a hero-star footprint) while keeping fine internal structure.
    // position scrambled per-axis with hash11 (the seed advances in arithmetic
    // steps, so a hash linear in seed would trace a line -> patterned positions).
    vec2 cpos = (vec2(hash11(seed * 2.53 + 4.0), hash11(seed * 1.87 + 9.0)) - 0.5) * 0.7;
    cpos *= 1.0 + fly;                           // entry: the object drifts outward
    // local frame with the warp transform: radial stretch (entry smear) + size grow
    // (exit grow-in). rdir is the outward radial through the object.
    vec2  rdir = normalize(cpos + vec2(1e-5));
    vec2  dd   = p - cpos;
    float al   = dot(dd, rdir);
    float pe   = dot(dd, vec2(-rdir.y, rdir.x));
    vec2  tl   = rdir * (al / stretch) + vec2(-rdir.y, rdir.x) * pe; // transformed displacement
    // per-destination random size: the configured size is the MAX; vary smaller.
    float szr  = mix(0.45, 1.0, hash11(seed * 4.1 + 13.0));
    vec2 lp   = tl / (M42_SIZE * grow * szr);    // M42 local frame (each style divides tl by its size)
    // Vivid's widest halo decays as exp(-0.32*r*r). Beyond six local
    // radii its contribution is negligible; avoid full-screen fractal noise.
    // M42 retains its nonzero background haze and must not use this cutoff.
    if (style > 1.5){
        vec2 vlp = tl / (VIVID_SIZE * grow * szr);
        if (dot(vlp, vlp) > 36.0){ ext = 1.0; return vec3(0.0); }
    }
    bool isM42 = (style > 0.5 && style < 1.5);   // style 1 = localised M42 object
    vec2 base = isM42 ? lp : p;                   // structure coordinate (M42 = local frame)
    vec2 q    = base * 1.6 + seed;

    // domain warp (low-octave, large-scale displacement) -> billowing gas
    vec2 w1 = vec2(fbm(q + 1.7),            fbm(q + vec2(4.3, 2.1)));
    vec2 w2 = vec2(fbm(q * 2.0 + 3.0 * w1), fbm(q * 2.0 + 3.0 * w1 + 9.0));
    vec2 qq = q + 1.7 * w1 + 0.8 * w2;

    // multi-scale FRACTAL structure (7 rotated octaves -> fine, organic detail)
    float body = fbmHi(qq);
    float fil  = 1.0 - turbHi(qq * 1.7 + seed * 0.5);  // filaments / rims, all scales
    float wisp = turbHi(qq * 3.3 + seed);              // finest high-freq texture
    float gas  = body * 0.72 + fil * 0.42 - wisp * 0.14;

    float hp = hash11(seed * 0.37 + 3.0);
    vec3  col;
    float dustMask = 1.0;                              // 1 = dust everywhere (sky fill)

    if (isM42){
        // === ORION (M42)-like: a localised object concentrated on a bright core ===
        float cd   = length(lp);                       // 0..~1 at one object radius
        float conc = exp(-cd * cd * 1.2);              // radial concentration (winged body)
        float env  = mix(0.08, 1.0, conc);             // gas localises; faint haze outside
        float dens = smoothstep(0.28, 0.92, gas) * env;
        float ion  = smoothstep(0.46, 0.95, gas) * env;
        // elongate the bright centre into a short radial trail during warp motion
        // (coreTrail), settling to a round point at rest. Only the core, not the wings.
        float lal  = dot(lp, rdir);                    // radial component (local frame)
        float lpe  = dot(lp, vec2(-rdir.y, rdir.x));   // perpendicular
        float hot  = exp(-(sq(lal / (1.0 + coreTrail))       + lpe * lpe) * 40.0); // Trapezium
        float halo = exp(-(sq(lal / (1.0 + coreTrail * 0.6)) + lpe * lpe) * 6.0);  // core glow

        vec3 cReflB = vec3(0.12, 0.18, 0.42);          // blue reflection (outer)
        vec3 cPink  = vec3(0.52, 0.22, 0.40);          // pink/magenta wings (H-alpha+refl)
        vec3 cTeal  = vec3(0.26, 0.58, 0.50);          // cyan-green core (O-III)
        vec3 cWhite = vec3(0.80, 0.97, 0.94);          // hot core
        col = cReflB;
        col = mix(col, cPink, smoothstep(0.05, 0.42, dens));
        col = mix(col, cTeal, smoothstep(0.40, 0.82, ion + halo * 0.6));
        col *= dens;
        col += cTeal  * halo * (0.7 + 1.0 * ion);      // green core glow
        col += cWhite * hot  * 1.8;                     // brighter white-hot centre
        // secondary blue reflection lobe (Running-Man flavour) in the LOCAL frame,
        // so it stretches/grows/drifts together with the object during warp (offset
        // in object radii, not raw screen units -- otherwise it desyncs and appears
        // detached while the object grows or smears).
        vec2  loff = vec2(0.35, 1.0) * (0.8 + 0.5 * hash11(seed * 0.9 + 5.0)); // object radii
        float rd   = length(lp - loff);
        col += vec3(0.14, 0.20, 0.48) * exp(-rd * rd / sq(0.7)) * (0.4 + 0.5 * body);

        // --- extra layers for realism ---
        // (1) fine ionisation-front filaments: sharp ridged threads in the dense
        //     gas -> the streaky, fibrous texture of real M42.
        float fineFil = 1.0 - turbHi(qq * 3.0 + seed * 1.3 + 30.0);
        float rim     = smoothstep(0.55, 0.96, fineFil) * dens;
        col += mix(cTeal, cWhite, 0.45) * rim * (0.30 + 0.6 * ion);
        // (2) warm dusty outer halo: a brown/pink reflection haze just outside the
        //     bright gas -> the object sits embedded in dust, not floating.
        float outer = smoothstep(0.20, 0.0, dens) * smoothstep(0.04, 0.5, conc);
        float dhz   = fbmHi(qq * 0.8 + seed + 40.0);
        col += vec3(0.20, 0.10, 0.11) * outer * dhz * 0.8;

        dustMask = smoothstep(0.05, 0.40, conc);       // dust only over the object
    } else if (style > 1.5){
        // === VIVID: a localised but BRIGHT, full, luminous gas cloud (a Hubble-Orion
        //     close-up). Unlike a faint nebula, the gas FILLS the object and glows;
        //     the DARK comes from dust lanes carving through it (the dark is the
        //     minority), not from a dark baseline. Rich colour regions (blue / magenta
        //     / amber-gold / teal) woven across it, with a brilliant white-gold core.
        vec2  vlp  = tl / (VIVID_SIZE * grow * szr);   // own (smaller) size; follows the warp transform
        float cd   = length(vlp);                      // 0..~1 at one object radius
        // soft localisation + a faint, wider outer halo so the boundary fades out
        // gradually instead of ending at a hard edge (max keeps the core unchanged).
        float conc = max(exp(-cd * cd * 1.0), 0.28 * exp(-cd * cd * 0.32));
        vec2  vp   = vlp * 2.4 + seed * 1.3;           // structure in the local frame
        vec2  w1v  = vec2(fbm(vp + 1.7), fbm(vp + vec2(4.3, 2.1)));
        vec2  vqq  = vp + 1.9 * w1v + 0.7 * vec2(fbm(vp * 2.1 + 3.0 * w1v),
                                                 fbm(vp * 2.1 + 3.0 * w1v + 9.0)); // billow
        float bodyV = fbmHi(vqq);                      // smooth gas body
        float filV  = 1.0 - turbHi(vqq * 1.7 + seed * 0.5); // bright filaments / rims
        float den   = bodyV * 0.70 + filV * 0.40;      // ~0..1 structure
        // bright FILLING gas: a high baseline (it glows across the object) lifted by
        // the structure -- not gated down to sparse knots.
        float gasA  = conc * (0.45 + 0.75 * smoothstep(0.15, 0.85, den));
        // dust lanes: the DARK accents carving through the bright gas (depth)
        float lane  = smoothstep(0.48, 0.78, turbHi(vqq * 0.95 + seed + 33.0));
        gasA *= 1.0 - 0.85 * lane;
        // colour regions woven by a hue field (large warm/cool + structure)
        float cmod  = smoothstep(0.30, 0.70, fbm(vlp * 0.55 + seed + 50.0) * 0.7 + bodyV * 0.4);
        vec3  cCool = mix(vec3(0.12, 0.20, 0.55), vec3(0.18, 0.55, 0.62), smoothstep(0.2, 0.9, den)); // blue->teal
        vec3  cWarm = mix(vec3(0.55, 0.22, 0.52), vec3(0.85, 0.62, 0.30), smoothstep(0.2, 0.9, den)); // magenta->amber
        col  = mix(cCool, cWarm, cmod) * gasA * 1.6;   // bright luminous gas
        // brilliant white-gold core where the gas is densest
        float core  = pow(smoothstep(0.62, 1.0, den), 2.0) * conc * (1.0 - lane);
        col += vec3(1.00, 0.95, 0.78) * core * 2.2;
        // two faint mist layers for depth/atmosphere: soft low-frequency veils that
        // extend the glow into the soft boundary (gated by conc, so they stay local).
        float mist1 = fbm(vlp * 0.7 + seed + 90.0);                       // broad outer haze
        col += mix(vec3(0.10, 0.16, 0.42), vec3(0.22, 0.28, 0.40), cmod) * mist1 * conc * 0.20;
        float mist2 = fbm(vlp * 1.5 + seed + 110.0);                      // finer veil
        col += mix(vec3(0.34, 0.20, 0.40), vec3(0.42, 0.34, 0.26), cmod) * mist2 * conc * 0.14;
        dustMask = smoothstep(0.05, 0.40, conc);       // dust only over the object
    } else {
        // === generic emission nebula filling the sky (H-alpha red dominant) ===
        float env  = mix(0.35, 1.0, smoothstep(0.10, 0.85, fbm(q * 0.5 + seed + 7.0)));
        float dens = smoothstep(0.30, 0.92, gas) * env;
        float ion  = smoothstep(0.48, 0.95, gas) * env;
        float core = pow(max(ion, 0.0), 4.0);          // hottest ionised knots
        vec3 cRefl = vec3(0.09, 0.12, 0.28);                               // blue reflection
        vec3 cSII  = vec3(0.34, 0.06, 0.08);                               // S-II deep red
        vec3 cHa   = mix(vec3(0.66, 0.14, 0.18), vec3(0.60, 0.11, 0.28), hp); // H-alpha
        vec3 cOIII = mix(vec3(0.16, 0.34, 0.30), vec3(0.12, 0.36, 0.40), hp); // O-III teal
        col = cRefl;
        col = mix(col, cSII,  smoothstep(0.04, 0.40, dens));
        col = mix(col, cHa,   smoothstep(0.25, 0.70, ion));
        col = mix(col, cOIII, smoothstep(0.70, 0.97, ion) * (0.25 + 0.5 * hp)); // teal accent
        col *= dens;
        col += mix(cHa, vec3(1.0, 0.92, 0.85), 0.6) * core * 0.6;          // white-pink cores
    }

    // fine granular mottling -> the gas is never flat, even where it's bright
    float grain = mix(0.78, 1.12, fbmHi(qq * 2.4 + seed + 3.0));
    col *= grain;

    // dust: a warped, multi-scale field -> fine FILAMENTARY dark lanes (not
    // smooth blobs). ext < 1 also dims the starfield behind, so the lanes read as
    // real silhouettes. dustMask confines it to the object for the M42 style.
    vec2  dq    = q + 0.9 * w1;
    ext = 1.0;
    if (dustMask > 0.0){
        float dustF = fbmHi(dq * 0.9 + seed + 20.0) * 0.65
                    + turbHi(dq * 1.8 + seed + 5.0) * 0.35;
        float dust = smoothstep(0.42, 0.72, dustF) * dustMask;
        ext = 1.0 - 0.85 * dust;
    }
    col *= ext;

    return max(col, 0.0) * NEBULA_GAIN;
}

// ---- jump state machine -------------------------------------
//  A streak is the screen segment [Q*zLo, Q*zHi] for a star at rest Q.
//   * entry : zLo=1 (star is the INNER end), zHi grows -> line extends
//             OUTWARD from the star.
//   * peak  : FLASH + reseed -- swap the entry field for the destination.
//   * exit  : zHi=1 (the star sits at its rest Q, the OUTER end of an
//             inward tail), zLo rises 1-CONV -> 1 so the tail retracts and
//             the star CONVERGES onto Q. Since cruise is also zk=1 -> Q,
//             the convergence target EXACTLY matches the new starfield
//             (no misalignment, no zoom reset).
void warpState(float t, out float zLo, out float zHi, out float warp,
               out float flash, out float coreGlow, out vec2 shake){
    // WARP_INTERVAL == 0 -> never warp: a permanently static starfield
    if (WARP_INTERVAL <= 0.0){
        zLo = 1.0; zHi = 1.0; warp = 0.0; flash = 0.0; coreGlow = 0.0;
        shake = vec2(0.0); return;
    }
    float ph = mod(t, CYCLE);

    if (ph < JUMP_T || ph >= EXIT_T){
        zLo = 1.0; zHi = 1.0; warp = 0.0;                 // cruise: points at Q
    } else if (ph < PEAK_T){
        // tails grow OUTWARD from the star: the first SLOW_T seconds it only
        // creeps out slowly (the gentle "starting to extend"), then it grows
        // the rest of the way to full length by the peak. Linear segments so
        // the slow onset is steady (no extra slow patch afterwards).
        float te    = ph - JUMP_T;                        // seconds into entry
        float entry = PEAK_T - JUMP_T;
        float g = (te < SLOW_T)
                ? (te / SLOW_T) * SLOW_FRAC
                : SLOW_FRAC + (1.0 - SLOW_FRAC) * ((te - SLOW_T) / (entry - SLOW_T));
        zLo = 1.0;
        zHi = 1.0 + EMAX * g;
        warp = g;
    } else {
        float d = smoothstep(0.0, 1.0, (ph - PEAK_T) / (EXIT_T - PEAK_T));
        zLo = 1.0 - CONV * (1.0 - d);                     // inward tail retracts...
        zHi = 1.0;                                        // ...to the star at Q
        warp = 1.0 - d;
    }

    flash = 2.2 * exp(-sq((ph - PEAK_T) / 0.22));         // flash at the field swap
    coreGlow = warp * smoothstep(0.5, 1.0, warp);         // bright centre near peak
    float chg = (ph > JUMP_T && ph < PEAK_T) ? warp : 0.0;
    shake = chg * 0.0035 * vec2(sin(t * 47.0), cos(t * 39.0));
}

// =============================================================
void mainImage(out vec4 fragColor, in vec2 fragCoord){
    vec2 R  = iResolution.xy;
    vec2 uv = fragCoord / R;
    vec4 term = texture(iChannel0, uv);
#if !BLEND_ALPHA
    float lum = max(max(term.r, term.g), term.b);
    float textMask = smoothstep(BG_LEVEL, BG_LEVEL + BG_SOFT, lum);
    // Fully covered text pixels cannot receive any background contribution.
    if (textMask >= 1.0){
        fragColor = vec4(term.rgb, 1.0);
        return;
    }
#endif
    vec2 p  = (fragCoord - 0.5 * R) / R.y;   // centred, aspect-correct

    float zLo, zHi, warp, flash, coreGlow; vec2 shake;
    warpState(iTime, zLo, zHi, warp, flash, coreGlow, shake);

    vec2  ps = p + shake;
    float r  = length(ps);

    // new region after each jump (seed advances at the peak flash/swap, so the
    // destination field is what decelerates into place). The per-LAUNCH offset
    // (gated by LAUNCH_RANDOM) recovers the constant launch wall-second from
    // floor(iDate.w - iTime); when disabled the field is fully deterministic in
    // iTime, which is what keeps it steady on platforms with a coarse iDate.w.
#if LAUNCH_RANDOM
    float launch = hash11(floor(iDate.w - iTime) + 0.5) * 977.0;
#else
    float launch = 0.0;
#endif
    // the +1.0 lands the FIRST cruise (floor == -1) on seed 0.0, a rich starting sky
    // (galactic disk + a hero sun) rather than the sparse sky that index rolled.
    float seed = (WARP_INTERVAL <= 0.0)
               ? launch                                   // never warp -> one fixed sky
               : mod((floor((iTime - PEAK_T) / CYCLE) + 1.0) * 131.7 + launch, 977.0);

    // roll a destination TYPE from the seed: most regions are ordinary star
    // fields, but rarely you arrive inside a nebula.
    float rtype = hash11(seed * 0.741 + 17.0);
    float isNeb = step(1.0 - NEBULA_PROB, rtype);
    // of the nebula destinations, roll ONE style: M42 or vivid (the generic screen-
    // filling red nebula has been removed). ~1/2 each.
    float r53 = hash11(seed * 0.53 + 29.0);
    float nebStyle = (r53 < 0.5) ? 1.0 : 2.0;

    // ---- radial zoom-blur: cost is K, not the star count --------
    //  q = ps/zk samples the field at receding "previous" positions;
    //  accumulating them smears each star into a radial streak whose
    //  length grows with `streak` and whose stars stream outward as
    //  `fly` grows. At cruise (fly=streak=0, K=1) it is the plain field.
    // rotate the whole field by a per-jump angle so each destination is
    // visibly a DIFFERENT sky (rotation about the centre keeps streaks
    // radial). The bright suns ride along, so they are never fixed.
    float sa = seed * 0.613;
    mat2  SR = mat2(cos(sa), -sin(sa), sin(sa), cos(sa));
    mat2  invSR = mat2(cos(sa), sin(sa), -sin(sa), cos(sa));  // undo rotation (screen axes)
    vec2  pr = SR * ps;

    // spike timing: crosses (hero + the ~0.01% field stars) appear only at rest
    // and EXTEND after arrival; crossAmt = still * spikeGrow (0 during warp).
    float spikeGrow = 1.0, still = 1.0;
    if (WARP_INTERVAL > 0.0){
        float phc = mod(iTime, CYCLE);
        float clock = (phc >= EXIT_T) ? (phc - EXIT_T)
                    : (phc < JUMP_T)  ? (phc + CYCLE - EXIT_T)
                                      : 0.0;
        spikeGrow = smoothstep(0.0, SPIKE_TIME, clock);
        still = (phc < JUMP_T || phc >= EXIT_T) ? 1.0
              : (phc < PEAK_T) ? 0.0
              : smoothstep(EXIT_T - 0.6, EXIT_T, phc);
    }
    float crossAmt = still * spikeGrow;            // = 1 (fully shown) when warp off

    // galactic-plane parameters (seed-only) + the dark dust field at the REST position,
    // computed ONCE here; the band-glow assembly below reuses them.
    float gga  = hash11(seed * 0.531 + 4.0) * 3.14159;
    vec2  ggN  = vec2(-sin(gga), cos(gga));               // across the band
    vec2  ggD  = vec2( cos(gga), sin(gga));               // along the band
    float ggO  = (hash11(seed * 0.917 + 8.0) - 0.5) * 0.7;
    float gcA  = (hash11(seed * 0.43 + 12.0) - 0.5) * 0.26;
    float gcF  = 0.8 + hash11(seed * 0.61 + 19.0) * 1.4;
    float gcP  = hash11(seed * 0.29 + 7.0) * 6.2831;
    float gbd  = dot(pr, ggN) - ggO - gcA * sin(dot(pr, ggD) * gcF + gcP);
    float gcen2= (hash11(seed * 0.71 + 5.0) - 0.5) * 0.8; // bulge location (matches stars)
    float galOn= step(0.5, hash11(seed * 0.331 + 2.0)) * (1.0 - isNeb); // ~50%: a band
    if (WARP_INTERVAL > 0.0){
        float pSeed = mod(seed - 131.7, 977.0);
        float pGal  = step(0.5, hash11(pSeed * 0.331 + 2.0))
                    * (1.0 - step(1.0 - NEBULA_PROB, hash11(pSeed * 0.741 + 17.0)));
        galOn *= 1.0 - pGal;
    }
    // FAR galaxy: independent rare roll (2%); it owns the sky, band suppressed there.
    float farOn = step(1.0 - GAL_FAR_PROB, hash11(seed * 0.857 + 31.0)) * (1.0 - isNeb);
    galOn *= (1.0 - farOn);
    // blaze sun: if a close blaze sun is present it dominates the sky -> suppress the
    // whole galactic band (they must not overlap).
    float blazeOn = step(hash11(seed * 2.71 + 13.0), BLAZE_PROB);
    galOn *= (1.0 - blazeOn);
    GalaxyBand band = GalaxyBand(ggN, ggD, ggO, gcA, gcF, gcP, gcen2, galOn);
    // dark gas visibility: full in cruise, GONE within 0.2s of the jump, returns near arrival.
    float dustVis = 1.0;
    if (WARP_INTERVAL > 0.0){
        float phd = mod(iTime, CYCLE);
        if (phd >= JUMP_T){
            dustVis = 1.0 - smoothstep(0.0, 0.2, phd - JUMP_T);
            dustVis = max(dustVis, smoothstep(EXIT_T - 0.5, EXIT_T, phd));
        }
    }
    // At rest this also feeds fieldStars. During warp the field resamples its
    // own dust, so the rest-position field is unnecessary while invisible.
    float gdark = (galOn > 0.0 && (warp <= 0.0 || dustVis > 0.0))
                ? galDust(pr, dot(pr, ggD), gbd, gcen2, seed, 1.0) : 0.0;
    float gdEff = gdark * dustVis;

    bool  warping = (zHi - zLo) > 0.001;
    // adaptive motion-blur sample count, driven by the streak LENGTH in time
    // (zHi - zLo), NOT by screen radius: at the climax the radial speed-lines
    // emanate from the centre, so centre pixels need the FULL sample count too.
    // The saving comes from the entry/exit ramps, where the streaks are short
    // everywhere at once. (1.1 == the max span: entry climax zHi-zLo = EMAX.)
    int   K = warping ? int(clamp(ceil((zHi - zLo) * (float(KMAX) / 1.1)),
                                  float(min(KMIN, KMAX)), float(KMAX))) : 1;
    vec2  rdir = normalize(pr + vec2(1e-5));         // radial direction from centre
    float el   = 1.0 + warp * EL;                    // dash stretch during warp
    // per-pixel dither for the blur phase. MUST be a decorrelated 2D hash: a
    // linear hash like hash11(dot(fragCoord, k)) has DIAGONAL iso-lines, and once
    // K drops below ~20 the residual sampling-phase error follows those lines and
    // shows up as diagonal "scratches" across the warp. hash22 has no such bias,
    // so any residual reads as fine grain instead.
    float jit  = hash22(fragCoord).x;
    // Dust is a broad modulation of star brightness, not the star geometry.
    // Evaluate it at up to four points along this pixel's sampling path and
    // interpolate for the remaining star samples. K <= 4 stays exact; cruise
    // reuses the full-detail rest field. Share band parameters across samples.
    vec4 trailDust = vec4(gdark);
    if (galOn > 0.0 && warp > 0.0 && K > 4){
        float detail = 1.0 - smoothstep(0.02, 0.30, warp);
        for (int j = 0; j < 4; j++){
            float sampleIndex = float(j) * float(K - 1) / 3.0;
            float z = mix(zLo, zHi, (sampleIndex + jit) / float(K));
            trailDust[j] = sampleBandDust(pr / z, seed, detail, band);
        }
    }
    vec3  stars = vec3(0.0);
    for (int k = 0; k < KMAX; k++){
        if (k >= K) break;
        float tt = (float(k) + jit) / float(K);
        float zk = mix(zLo, zHi, tt);                // segment [Q*zLo, Q*zHi]
        vec2  q  = pr / zk;
        // MAX (not sum/K): every point on the streak keeps the star's FULL
        // brightness -- so even the short early streaks read brightly.
        float dark = gdark;
        if (galOn > 0.0 && warp > 0.0){
            if (K <= 4){
                dark = sampleBandDust(q, seed, 1.0 - smoothstep(0.02, 0.30, warp), band);
            } else {
                float dustIndex = float(k) * 3.0 / float(K - 1);
                int d0 = min(int(dustIndex), 2);
                dark = mix(trailDust[d0], trailDust[d0 + 1], dustIndex - float(d0));
            }
        }
        stars = max(stars, fieldStars(q, seed, rdir, el, zk, warp, invSR, crossAmt,
                                      dark, band, farOn, isNeb));
    }
    stars *= STAR_GAIN;

    stars += heroStars(pr, zLo, zHi, warp, seed, invSR, SR, spikeGrow, still, R.x / R.y);
    stars += blueStar(pr, zLo, zHi, seed, SR, still, R.x / R.y);
    // (the blaze sun and its WASH-OUT are applied at the SPACE level below, after the
    // whole scene is assembled, so everything -- stars, band, galaxy -- goes dark
    // around it and only the blaze itself shows there.)

    // brighten hard toward the climax so the streaks blaze & the screen fills
    stars *= 1.0 + warp * WARP_GLOW;
    stars *= mix(vec3(1.0), vec3(0.80, 0.88, 1.15), warp * 0.5);

    // ---- assemble the frame ---------------------------------
    vec3 space = vec3(0.004, 0.006, 0.012);
    space += stars;

    // galactic band glow: faint diffuse light of unresolved stars + dust lanes,
    // along the same plane the field is densified on. A cruise feature (fades
    // during the jump). Gated by the frame-uniform galOn, so on no-disk skies its
    // two fbm (dust/lane) are skipped. Reuses the plane parameters and gdark above.
    if (galOn > 0.0){
        float along= dot(pr, ggD);
        // band width TAPERS: THICK at the bulge centre, narrowing toward the ends (a
        // lens/spindle), so wT scales the across-band width by along-position.
        float wT   = mix(0.42, 1.0, exp(-sq((along - gcen2) / (GAL_BULGE * 1.4))));
        // wider fog across the band, plus a faint broad outer halo so the disk has a
        // larger, thin white-fog region around the dense core.
        float gband= exp(-gbd * gbd / sq(GAL_WIDTH * wT * 1.9))
                   + 0.35 * exp(-gbd * gbd / sq(GAL_WIDTH * wT * 3.4));
        float gbul = exp(-sq((along - gcen2) / GAL_BULGE)); // bulge concentration along band
        // the fog thins toward the OUTSIDE along the band (away from the bulge), so
        // the glow concentrates near the centre instead of a uniform full band. A
        // floor keeps a faint band out to the edges.
        float alongFade = mix(0.40, 1.0, exp(-sq((along - gcen2) / (GAL_BULGE * 2.2))));
        // very-core factor (tight across AND along) -> yellow tint at the centre only
        float core2 = exp(-(sq(gbd / (GAL_WIDTH * wT * 0.4)) + sq((along - gcen2) / (GAL_BULGE * 0.35))));
        float dust = fbm(pr * 3.0 + seed);
        float lane = smoothstep(0.35, 0.70, fbm(pr * 7.0 + seed + 11.0));
        vec3  gcol = mix(vec3(0.05, 0.05, 0.07), vec3(0.11, 0.10, 0.10), dust);
        gcol = mix(gcol, vec3(0.15, 0.14, 0.11), core2 * 0.3);  // faint yellow ONLY at the very core
        // dark-dot stipple: many soft dark specks break the smooth haze into a
        // granular "countless tiny stars" texture (the disk is unresolved stars,
        // not plain mist). Fully killed under dark gas clouds (so they stay smooth);
        // denser/darker toward the bulge core (gbul).
        float stip = galStipple(pr) * (1.0 - smoothstep(0.02, 0.20, gdEff));
        // lighter dots toward the bulge CENTRE (dense fog) -> faint grey there; darker
        // out in the thinner disk. (fogLvl is highest at the bright bulge core.)
        float fogLvl = gband * alongFade;
        float stipDark = clamp(GAL_STIPPLE * stip, 0.0, 0.85)
                       * mix(1.0, 0.2, smoothstep(0.3, 1.1, fogLvl));
        // the fog thickens markedly toward the bulge core (1 + 1.2*gbul).
        space += gcol * gband * alongFade * (1.0 + 1.2 * gbul) * GAL_GLOW
                 * (1.0 - 0.6 * lane) * (1.0 - gdEff) * (1.0 - 0.85 * warp)
                 * (1.0 - stipDark);
        // beyond the fog edge: as the white fog fades laterally it resolves into a
        // layer of faint WHITE point-noise (the disk's outermost unresolved stars) --
        // same fog colour/brightness, in the band region just past the fog, fading
        // along the disk and during the jump.
        float ptEnv = exp(-gbd * gbd / sq(GAL_WIDTH * wT * 5.2)) // wide band envelope (tapered)
                    * smoothstep(0.35, 0.02, gband)         // only where the fog is faint/gone
                    * alongFade;
        float wpts  = galStipple(pr + vec2(37.0, 19.0));    // white-dot pattern (decorrelated)
        space += vec3(0.09, 0.09, 0.11) * wpts * ptEnv * 0.82 * (1.0 - 0.85 * warp);
        // dense, bright, COLOURED star cloud along the disk (the Milky Way's packed
        // stars). Drawn BEFORE the silhouette below, so the dark lanes carve straight
        // through it -- leaving bright star clouds right up against the dark edges
        // (that boundary contrast IS the look, not a ring traced on the edge).
        // (the dense bright star clouds along the disk are now drawn in fieldStars,
        // using the SAME dustStars + gating, so they STREAK with the field during the
        // warp -- identical at rest, tails during the jump. See the carpet block there.)
        // (the bright rim/outline glow that traced the dark-cloud boundaries has been
        // removed -- no light contour line around the clouds.)
        // the dark clouds silhouette the bulge: darken what's BEHIND them (field
        // stars + background), so they read as genuinely black dust rather than just
        // a gap in the fog. Vanishes within 0.2s of the jump (via dustVis in gdEff).
        space *= 1.0 - 0.85 * gdEff;
        // a sparse scatter of FOREGROUND stars over the dark lanes (after the
        // silhouette = in front of the dust), so the dark rift isn't totally empty.
        if (gdark > 0.02){
            space += dustStars(pr, 115.0 * DENS, seed + 61.0, rdir, 1.0, 1.0, 0.10, 1.4)
                     * STAR_GAIN * dustVis;
        }
    }

    // FAR galaxy: a whole inclined spiral drawn as a self-contained object (2% of skies).
    if (farOn > 0.5){
        // FAR view: a whole inclined spiral galaxy as a self-contained object. It
        // never translates -- the diffuse body + star points are drawn IN PLACE and
        // only fade; the warp motion is a faint GLOW that streams radially outward
        // from the galaxy (and retracts on arrival). The star specks also stretch a
        // little via `el`, but the glow tail is the main "reaching into the jump" cue.
        // galaxy centre in pr-space (same placement as galaxyFar).
        float pang = hash11(seed * 0.37 + 2.0) * 6.2831;
        float prad = mix(0.34, 0.48, hash11(seed * 0.53 + 4.0));
        vec2  gc   = prad * vec2(cos(pang) * 1.4, sin(pang));
        float phg  = (WARP_INTERVAL > 0.0) ? mod(iTime, CYCLE) : 0.0;
        if (phg >= JUMP_T && phg < PEAK_T){
            // entry: the glow band SLOWLY draws outward from the galaxy, and as it
            // lengthens the crisp body DISSOLVES into it (cross-fade body -> band), so
            // the galaxy smears into its own tail. Everything then fades before the flash.
            // Only the DIFFUSE body is handled here (the resolved stars stream with the
            // field in fieldStars). The diffuse assimilates EARLY into the glow, which
            // BRIGHTENS as it does; the glow band then draws out very gradually.
            float te   = phg - JUMP_T;
            float pBody = smoothstep(0.0, 1.2, te);        // diffuse dissolves quickly/early
            float pTail = pow(clamp(te / 4.0, 0.0, 1.0), 2.6); // band extends very slowly
            float fade  = 1.0 - smoothstep(3.5, 4.0, te);  // brief fade before the field swap
            space += galaxyFar(pr, seed) * (1.0 - pBody) * fade; // diffuse dissolves into the glow
            float L = 0.025 + pTail * 0.22;                // band draws out slowly
            // glow BRIGHTENS as the body assimilates, then its head DIMS as the tail
            // draws out -> the bright bulge light migrates into the tail instead of
            // staying as a bright blob at the base.
            space += galaxyGlow(pr, gc, L) * (0.5 + 1.9 * pBody) * (1.0 - 0.7 * pTail) * fade;
        } else if (phg >= PEAK_T){
            // exit: the reverse -- the glow band appears (body assimilated), then it
            // RETRACTS and the crisp diffuse body re-forms as it settles.
            float ex    = (phg - PEAK_T) / (EXIT_T - PEAK_T);
            float gExit = 0.76;                           // earlier than the hero (0.875)
            float a     = smoothstep(gExit, 1.0, ex);     // 0 at appearance -> 1 settled
            float ap    = smoothstep(0.0, 0.22, a);       // eases in
            if (ap > 0.001){
                float bodyAmt = smoothstep(0.5, 1.0, a);  // diffuse re-forms late/quick
                space += galaxyFar(pr, seed) * bodyAmt * ap; // diffuse body re-forms
                // the galaxy (body + its field stars) settles FIRST; the glow is NOT
                // slapped on bright with it. It eases in GRADUALLY as the galaxy comes
                // to rest, arriving at the faint resting halo (continuous with cruise).
                float gIn = smoothstep(0.0, 0.9, a);      // glow fades in gradually
                float L   = 0.03 + (1.0 - a) * 0.12;      // a gentle band receding to the halo
                space += galaxyGlow(pr, gc, L) * gIn * 0.4 * ap;
            }
        } else {
            space += galaxyFar(pr, seed);                 // cruise: diffuse body at rest
            space += galaxyGlow(pr, gc, 0.03) * 0.4;      // faint resting halo (matches exit's end)
        }
    }

    // rare nebula GAS -- vanishes quickly once the jump begins (gone by warp
    // ~0.22) and settles back in only on arrival. Its dust lanes (ext) dim the
    // starfield behind, so they read as silhouettes. The embedded stars are
    // drawn with the field (in fieldStars), so they streak through the jump.
    if (isNeb > 0.5){
        // warp choreography. M42 (localised): entry stretches it radially and
        // blurs it off-screen in ~0.6s; exit makes it appear small at hero timing
        // and grow to full size. Generic (sky fill): the old quick fade with the jump.
        float nebGrow = 1.0, nebStretch = 1.0, nebFly = 0.0, nebVis = 1.0, nebCoreTrail = 0.0;
        if (WARP_INTERVAL > 0.0){
            float ph = mod(iTime, CYCLE);
            if (nebStyle > 0.5){                         // localised objects (M42 + vivid)
                if (ph >= JUMP_T && ph < PEAK_T){
                    float te = ph - JUMP_T;
                    nebStretch = 1.0 + te * 22.0;        // elongate along the radial
                    nebFly     = te * 4.0;               // recede outward, off-screen
                    nebVis     = exp(-te / 0.13);        // gone in ~0.4s
                } else if (ph >= PEAK_T){
                    float ex = (ph - PEAK_T) / (EXIT_T - PEAK_T);
                    float a  = smoothstep(HERO_EXIT, 1.0, ex); // appear at hero-ish timing
                    nebGrow      = mix(0.12, 1.0, a);    // grow small -> full size
                    nebVis       = smoothstep(0.0, 0.2, a);
                    nebCoreTrail = (1.0 - a) * 0.9;      // a little core trail, gone at rest
                }
            } else {
                nebVis = 1.0 - smoothstep(0.0, 0.22, warp);
            }
        }
        // Exit hides the gas completely; entry's exponential fade becomes
        // negligible. Avoid evaluating high-octave noise for invisible gas.
        if (nebVis > 0.0001){
            float ext;
            vec3 neb = nebula(pr, seed, nebStyle, nebGrow, nebStretch, nebFly, nebCoreTrail, ext);
            space = space * mix(1.0, ext, nebVis) + neb * nebVis;
        }
    }

    // blaze-sun WASH-OUT: a close blindingly-bright sun drowns EVERYTHING around it.
    // Darken the whole assembled scene near it -- fully BLACK within ~0.30 (covering the
    // sunburst rays), fading back in only from mid distance -- then draw the blaze on
    // top. Only when it is a static sun (still); during warp it streaks instead.
    if (blazeOn > 0.5){
        float ha   = hash22(vec2(seed * 1.31 + 3.7, seed * 0.83 + 9.1)).x * 6.2831;
        float hr   = mix(BLAZE_RING, 0.46, hash22(vec2(seed * 0.61 + 5.2, seed * 1.07 + 2.4)).x);
        vec2  bpos = SR * (vec2(cos(ha) * (R.x / R.y), sin(ha)) * hr);
        float wash = smoothstep(0.30, 0.68, length(pr - bpos)); // 0 dark -> 1 full
        space *= mix(1.0, wash, still);
    }
    space += blazeSun(pr, seed, invSR, SR, R.x / R.y);

    space += vec3(0.55, 0.7, 1.0) * coreGlow * exp(-r * r * 3.0) * 0.7;  // climax core
    space += vec3(0.90, 0.95, 1.0) * clamp(flash, 0.0, 2.6);            // jump flash

    float vig = smoothstep(1.4, 0.25, r);
    space *= mix(0.65, 1.0, vig);
    space  = 1.0 - exp(-space * 1.9);        // soft filmic exposure
    space  = pow(space, vec3(0.95));

    // ---- composite the terminal on top ----------------------
#if BLEND_ALPHA
    vec3 outc = term.rgb + space * (1.0 - term.a);
#else
    vec3  outc     = mix(space, term.rgb, textMask);
#endif

    fragColor = vec4(outc, 1.0);
}
