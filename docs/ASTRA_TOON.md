# Godot 4 · Vorschlag für drei weiche Lichtstufen

[Materialwerte und Zuordnung je Strecke](ASTRA_LOOK.md)

Der folgende Entwurf ist für die Übernahme in ein eigenes ShaderMaterial gedacht. Er ist im Projekt weder aktiv noch getestet. Nur der direkte diffuse Anteil wird in drei Stufen unterteilt. Der spiegelnde Anteil verwendet eine GGX-Verteilung mit Schlick-Fresnel und bleibt kontinuierlich. Die indirekte Reflexion liefert Godot über Sky, ReflectionProbes und gegebenenfalls SSR. Dafür die normale PBR-Ausgabe aktiv lassen. Forward+ mit Pixelbeleuchtung verwenden.

## Belegung

* Im einfachen Modus jeweils Albedo, Tangentennormale und ORM des Modells einsetzen. Für die neun Einzelsets `use_separate` einschalten und AO, Roughness und Metallic separat binden. Ohne Werte-Maps die beiden Faktoren auf die Zahlen aus der Materialtabelle setzen und die weißen Standardtexturen beibehalten.
* Für die vier Terrain-Schichten jeweils ein Texture2DArray aus den vier gleich großen Bildern eines Typs bilden. Die Reihenfolge für alle vier Arrays ist R, G, B, A aus der Streckentabelle. `use_layers` und `use_macro` einschalten und `map_min` und `map_max` auf die jeweilige Strecke setzen. Die Standardgrenzen gehören zu Glacier. Die Splat-Karte als lineare Datentextur ohne Alpha-Randkorrektur binden. Cliff-, Firn- und Thaw-Flächen können ihre eigenen Einzelmaterialien behalten.
* Der Terrainmodus ist für die flacheren Flächen gedacht. Die Tangenten werden hier an die Weltprojektion angepasst. Bei Wänden und beim Kart bleibt die UV-Ausrichtung des Modells erhalten. Bei nicht vorhandenen Normalmaps die Normalstärke auf null setzen.
* Bei Wasser können die UVs mit `flow` bewegt werden, beispielsweise (0.023, −0.012) pro Sekunde. Für Klarlack den entsprechenden Slot einzeln zuweisen und `coat` auf 0.36 setzen. Auf dem gepackten Kart-Atlas zusätzlich `coat_masked` aktivieren. Godots Clearcoat-Parameter und der eigene direkte Glanz sind eine Annäherung an Cycles.

```glsl
shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

uniform sampler2D base_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable; // sRGB-Farbe
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable; // OpenGL-Tangentennormale
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap, repeat_enable; // R AO, G Roughness, B Metallic
uniform bool use_separate = false; // Einzelmaps anstelle von ORM
uniform sampler2D ao_tex : hint_default_white, filter_linear_mipmap, repeat_enable; // AO linear
uniform sampler2D rough_tex : hint_default_white, filter_linear_mipmap, repeat_enable; // Roughness linear
uniform sampler2D metal_tex : hint_default_white, filter_linear_mipmap, repeat_enable; // Metallanteil linear
uniform vec4 tint : source_color = vec4(1.0); // Multiplikator der linearen Grundfarbe
uniform bool use_vertex_tint = false; // Höhenfarbe des GLB mitnehmen
uniform vec2 uv_scale = vec2(1.0); // UV-Wiederholungen im Einzelmodus
uniform vec2 flow = vec2(0.0); // Bewegung pro Sekunde im Einzelmodus

uniform bool use_layers = false; // Vier Terrain-Schichten aktivieren
uniform sampler2D splat_tex : filter_linear, repeat_disable; // Verteilung in XZ, alle vier Kanäle als Daten
uniform sampler2DArray layer_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable; // Albedos in RGBA-Reihenfolge
uniform sampler2DArray layer_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable; // Normalen in identischer Reihenfolge
uniform sampler2DArray layer_orm : filter_linear_mipmap, repeat_enable; // ORM in identischer Reihenfolge
uniform sampler2DArray layer_blend : filter_linear_mipmap, repeat_enable; // Graustufenmasken
uniform vec2 map_min = vec2(-171.0, -1544.69934); // Minimum XZ in Metern
uniform vec2 map_max = vec2(1257.59448, 215.94972); // Maximum XZ in Metern
uniform float tile_m : hint_range(0.1, 50.0) = 5.0; // Größe einer Bodenkachel in Metern
uniform float breakup : hint_range(0.0, 1.8) = 0.7; // Unregelmäßigkeit der Mischkante
uniform bool use_macro = false; // Großflächige Variation aktivieren
uniform sampler2D macro_tex : filter_linear_mipmap, repeat_enable; // RGB-Fleckenmuster linear
uniform float macro_m : hint_range(5.0, 500.0) = 190.0; // Wiederhollänge in Metern
uniform float brightness : hint_range(0.0, 0.5) = 0.18; // Helligkeitsvariation
uniform float warmth : hint_range(0.0, 0.3) = 0.08; // Warm-Kalt-Variation

uniform float normal_gain : hint_range(0.0, 2.0) = 0.68; // Normalstärke
uniform float rough_factor : hint_range(0.0, 1.0) = 1.0; // Mit Roughness-Map auf 1 lassen
uniform float metal_factor : hint_range(0.0, 1.0) = 0.0; // Bei Metall- oder Kart-Map auf 1 setzen
uniform float spec_level : hint_range(0.0, 1.0) = 0.5; // 0.5 entspricht frontal ca. 4 Prozent
uniform float coat : hint_range(0.0, 1.0) = 0.0; // Optionaler Klarlack
uniform float coat_rough : hint_range(0.02, 1.0) = 0.115; // Breite des Lackreflexes
uniform bool coat_masked = false; // Nur glatte Bereiche lackieren
uniform float coat_cut : hint_range(0.0, 1.0) = 0.39; // Roughness-Grenze im Kart-Atlas
uniform vec3 levels = vec3(0.09, 0.49, 0.89); // Schatten, Halbton, Licht
uniform vec2 cuts = vec2(0.25, 0.70); // Grenzen für N·L
uniform float feather : hint_range(0.001, 0.2) = 0.077; // Übergangsbreite der Lichtstufen
uniform vec3 rim_color : source_color = vec3(0.77, 0.90, 1.0); // Kühle Lichtkante
uniform float rim_gain : hint_range(0.0, 0.3) = 0.035; // Schwacher Saum
uniform float rim_power : hint_range(1.0, 10.0) = 4.0; // Konzentration auf die Silhouette

varying vec3 world_pos;

void vertex() {
    world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec3 decode_normal(vec3 encoded) {
    vec2 xy = encoded.xy * 2.0 - 1.0;
    return vec3(xy, sqrt(max(0.0, 1.0 - dot(xy, xy))));
}

void fragment() {
    vec2 uv = UV * uv_scale + TIME * flow;
    vec3 color = vec3(0.0);
    vec3 orm = vec3(0.0);
    vec3 nrm = vec3(0.0);
    if (use_layers) {
        vec2 planar = world_pos.xz / tile_m;
        vec2 suv = (world_pos.xz - map_min) / max(map_max - map_min, vec2(0.001));
        vec4 w = texture(splat_tex, clamp(suv, vec2(0.0), vec2(1.0)));
        for (int i = 0; i < 4; i++) {
            float m = texture(layer_blend, vec3(planar, float(i))).r;
            w[i] += breakup * (m - 0.5) * w[i] * (1.0 - w[i]);
        }
        w = max(w, vec4(0.0));
        float total = dot(w, vec4(1.0));
        w = total > 0.0001 ? w / total : vec4(1.0, 0.0, 0.0, 0.0);
        for (int i = 0; i < 4; i++) {
            vec3 p = vec3(planar, float(i));
            color += w[i] * texture(layer_color, p).rgb;
            orm += w[i] * texture(layer_orm, p).rgb;
            nrm += w[i] * decode_normal(texture(layer_normal, p).rgb);
        }
        vec3 axis = (VIEW_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz;
        vec3 tangent = normalize(axis - NORMAL * dot(NORMAL, axis));
        vec3 bitangent = normalize(cross(tangent, NORMAL));
        NORMAL = normalize(NORMAL * max(nrm.z, 0.001) +
            normal_gain * (tangent * nrm.x + bitangent * nrm.y));
    } else {
        color = texture(base_tex, uv).rgb;
        orm = use_separate ? vec3(texture(ao_tex, uv).r, texture(rough_tex, uv).r,
            texture(metal_tex, uv).r) : texture(orm_tex, uv).rgb;
        nrm = decode_normal(texture(normal_tex, uv).rgb);
        NORMAL = normalize(NORMAL * max(nrm.z, 0.001) +
            normal_gain * (TANGENT * nrm.x + BINORMAL * nrm.y));
    }
    if (use_macro) {
        vec3 m = texture(macro_tex, world_pos.xz / macro_m).rgb * 2.0 - 1.0;
        color *= vec3(1.0 + brightness * m.r) + warmth * vec3(m.g, m.b, -m.g);
    }
    ALBEDO = color * tint.rgb * (use_vertex_tint ? COLOR.rgb : vec3(1.0));
    AO = orm.r;
    ROUGHNESS = clamp(orm.g * rough_factor, 0.04, 1.0);
    METALLIC = clamp(orm.b * metal_factor, 0.0, 1.0);
    SPECULAR = spec_level;
    CLEARCOAT = coat * (coat_masked ? 1.0 - step(coat_cut, ROUGHNESS) : 1.0);
    CLEARCOAT_ROUGHNESS = coat_rough;
    EMISSION = rim_color * rim_gain * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
}

float ggx(float r, float nh, float nl, float nv) {
    float a = r * r;
    float a2 = a * a;
    float d = nh * nh * (a2 - 1.0) + 1.0;
    float dist = a2 / max(PI * d * d, 1e-10);
    float k = (r + 1.0) * (r + 1.0) * 0.125;
    float g = nl / mix(nl, 1.0, k) * nv / mix(nv, 1.0, k);
    return dist * g / max(4.0 * nv, 0.0001);
}

void light() {
    float nl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
    float nv = max(dot(NORMAL, VIEW), 0.0001);
    vec3 h = normalize(LIGHT + VIEW + NORMAL * 0.00001);
    float nh = clamp(dot(NORMAL, h), 0.0, 1.0);
    float edge = pow(1.0 - clamp(dot(VIEW, h), 0.0, 1.0), 5.0);
    vec3 f0 = mix(vec3(0.16 * spec_level * spec_level), ALBEDO, METALLIC);
    vec3 f = f0 + (vec3(1.0) - f0) * edge;
    vec2 gate = smoothstep(cuts - vec2(feather), cuts + vec2(feather), vec2(nl));
    float band = mix(mix(levels.x, levels.y, gate.x), levels.z, gate.y);
    vec3 energy = LIGHT_COLOR * ATTENUATION;
    DIFFUSE_LIGHT += (vec3(1.0) - f) * (1.0 - METALLIC) * band * energy / PI;
    float varnish = coat * (coat_masked ? 1.0 - step(coat_cut, ROUGHNESS) : 1.0);
    float cf = varnish * (0.04 + 0.96 * edge);
    vec3 gloss = f * ggx(ROUGHNESS, nh, nl, nv) * (1.0 - cf);
    gloss += vec3(cf * ggx(coat_rough, nh, nl, nv));
    SPECULAR_LIGHT += gloss * energy * SPECULAR_AMOUNT;
}
```

## Optionale Kontur

Als separater Next Pass für geschlossene Silhouetten wie Kart oder Felsen. Bei offenen Flächen, bei Vegetationskarten und auf der Fahrbahn weglassen. Die Breite ist hier in Pixeln angegeben. Für den unveränderten Referenzlook den Pass deaktivieren.

```glsl
shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;

uniform vec3 ink : source_color = vec3(0.08, 0.06, 0.13); // Dunkles Violett
uniform float pixels : hint_range(0.0, 6.0) = 1.6; // Konturbreite in Bildschirm-Pixeln

void vertex() {
    vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
    vec3 n = normalize(MODELVIEW_NORMAL_MATRIX * NORMAL);
    vec2 direction = (PROJECTION_MATRIX * vec4(n, 0.0)).xy * VIEWPORT_SIZE;
    direction /= max(length(direction), 0.0001);
    clip.xy += 2.0 * direction * pixels * clip.w / VIEWPORT_SIZE;
    POSITION = clip;
}

void fragment() {
    ALBEDO = ink;
}
```
