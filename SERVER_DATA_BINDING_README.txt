NINJA LEGACY - SERVER CHARACTER DATA BINDING

What changed
1. Character Select requests SystemLoginService.getCharacterData when a character tile is selected.
2. The response is cached by char_id for the current login session.
3. A quick switch between character tiles will not apply an older response to the newly selected character.
4. PLAY uses the cached detail response, or waits for the active request to finish.
5. Gold, TP, SS and talent slots in Character Select use character_data values when available; otherwise they fall back to getAllCharacters summary fields. Main Menu stats use the detailed response first.
6. Server appearance values are normalized into Session.character_appearance when the matching fields exist.

Appearance field names
The original Ninja Sage SWF OutfitManager references these Character fields: character_weapon, character_back_item, character_set, character_hair, character_face, character_color_hair and character_color_skin. Its profile/preset data also refers to sets.weapon, sets.back_item, sets.clothing, sets.hairstyle/hair_style, sets.face, sets.hair_color and sets.skin_color. The Godot adapter reads these known names from character_data, the response root, and supported sets containers.

How to verify
1. Open the project in Godot 4.7 and start the game.
2. Log in as usual.
3. Open Character Select. The selected character should show a short status: 'Memuat data karakter dari server...' followed by 'Data karakter tersinkron dari server.'
4. Select another character. It should request its own detail payload. Select characters quickly in succession to test stale-response handling.
5. Press PLAY. If detail data is already cached, Main Menu should open immediately; otherwise it waits for the detail request.
6. Inspect the Godot Output panel for lines beginning [CharacterData]. The line includes response keys and recognized appearance values, but no session credentials.

Important limitations
- This adapter can capture appearance IDs and colors, but the preview is not yet server-driven. Renderer assets for the corresponding server IDs must be extracted/validated and mapped before applying them. Existing Set 001 / Set 6000 dropdown remains a LOCAL visual test selector.
- No guessed sprite IDs were added.
- API URL remains http://ninjasage.test/api/call, matching the submitted project.
- Godot 4.7 runtime testing is still required.
