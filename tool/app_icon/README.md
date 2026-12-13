# App icon

The icon (a recipe book with a plate of salad on the cover, on a deep-orange gradient) is drawn in code in
`app_icon_painter.dart`, so every size and store asset comes from one source.

## Compare designs

`app_icon_painter.dart` keeps several designs (`IconDesign`: bowl, book, bookPlate, sheet, plate);
`appIconDesign` is the shipped one. To see them all side by side (iOS, Android, small sizes, themed icon):

```sh
flutter test tool/app_icon/preview_app_icon_test.dart   # writes build/app_icon_preview.png
```

## Regenerate after changing the artwork

```sh
flutter test tool/app_icon/generate_app_icon_test.dart   # renders assets/app_icon/*.png
dart run flutter_launcher_icons                           # Android mipmaps + adaptive icon, iOS AppIcon set
```

`flutter_launcher_icons` 0.14 wrongly sets
`ASSETCATALOG_COMPILER_GENERATE_SWIFT_ASSET_SYMBOL_EXTENSIONS = AppIcon` in
`ios/Runner.xcodeproj/project.pbxproj`; change both occurrences back to `YES` after running it.

## Files

| File | Use |
|---|---|
| `assets/app_icon/icon.png` | 1024×1024, opaque: iOS icon set, legacy Android icons |
| `assets/app_icon/foreground.png` | Android adaptive foreground (transparent, motif inside the safe zone) |
| `assets/app_icon/background.png` | Android adaptive background (gradient) |
| `assets/app_icon/monochrome.png` | Android 13+ themed icon (white silhouette, heart cut out) |
| `assets/app_icon/store/google_play_512.png` | Google Play Console → Store listing → App icon (512×512, no alpha) |
| `assets/app_icon/store/app_store_1024.png` | App Store (1024×1024, no alpha); Xcode also takes it from the icon set |

`assets/app_icon/` is not listed under `flutter: assets:` in pubspec, so it isn't bundled into the app.
