# UI modding glossary

- **FAF:** Forged Alliance Forever; name the game patch/build separately from the launcher version.
- **UI mod:** client-side mod declared with `ui_only`; this alone does not prove that a particular API call is simulation-independent.
- **MAUI:** the game’s UI controls, layout and event layer.
- **ReUI:** optional library with separately versioned components.
- **UID:** release identity in `mod_info.lua`, used by the game and by explicit mod dependencies.
- **Action ID / chord:** stable key action name versus its current physical key combination; they are not interchangeable.
- **Logical position / screen position:** an unscaled preference versus a rendered location at the current resolution and UI scale.
- **Build evidence:** a version or log stamp identifies the code that loaded. It does not show that a feature was exercised.
