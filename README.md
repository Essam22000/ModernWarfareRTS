# MODERN WARFARE RTS — Visual Upgrade

This is an upgraded Godot 4.3 source project based on the supplied v0.2 project.

## Visual improvements in this revision
- Procedural desert ground texture with multi-octave noise.
- Atmospheric procedural sky, filmic tone mapping and distance fog.
- Warmer directional sunlight and longer shadow distance.
- Road shoulders and lane markings.
- Extra environmental debris and desert vegetation.
- More detailed ground vehicles with track wheels, hubs, lights and turret details.
- Improved infantry silhouettes and equipment.
- Dedicated helicopter silhouette for the USA gunship unit.
- Additional aircraft cockpit, wing and missile details.
- Extra facade and rooftop details on base buildings.

## Important limitations
This is a visual pass using procedural geometry and generated textures. It improves the existing prototype, but it does **not** yet include professionally authored high-poly vehicle/building assets, skeletal character animations, advanced terrain sculpting, or cinematic VFX. Those require dedicated 3D assets and further optimization/testing on target Android devices.

## Build
The project targets Godot 4.3 and Android. Upload the repository contents to GitHub, including `.github/workflows/build.yml`, then run **Actions → Build APK**. Download the APK artifact only after the workflow succeeds.

The APK has not been built or device-tested as part of this source update.
