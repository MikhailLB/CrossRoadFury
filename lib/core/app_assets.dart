/// Centralized asset paths for Crossroad Fury.
class AppAssets {
  AppAssets._();

  static const String _img = 'assets/images';
  static const String _loading = 'assets/loading';

  // Backgrounds / rooms
  static const String bgStart = '$_img/bg_start.webp';
  static const String bgStart2 = '$_img/bg_start_2.webp';
  static const String bgLines = '$_img/bg_lines.webp';
  static const String bgEnd = '$_img/bg_end.webp';
  static const String bgFull = '$_img/bg_full.webp';

  // Scene props
  static const String barrier = '$_img/barrier_2.png';
  static const String tape = '$_img/Tape.webp';
  static const String redCarpet = '$_img/red_carpet.webp';
  static const String bush1 = '$_img/bush1.webp';
  static const String bush2 = '$_img/bush2.webp';
  static const String hatchDefault = '$_img/hatch_gray.png';
  static const String hatchGold = '$_img/hatch_gold.webp';

  // Cars
  static const String carTaxi = '$_img/Car_Taxi.webp';
  static const String carPolice = '$_img/Car_Police.webp';
  static const String carFire = '$_img/Car_FireFighter.webp';
  static const String carVan = '$_img/Car_Van.webp';

  static const List<String> cars = [carTaxi, carPolice, carFire, carVan];

  // Chicken
  static const String chicken = '$_img/chicken.webp';
  static const String chickenDead = '$_img/chicken_dead.webp';
  static const String feathers = '$_img/Feathers.webp';

  // Branding
  static const String gameName = '$_img/Game_Name.webp';
  static const String gameName2 = '$_img/Game_Name_2.webp';
  static const String icon = '$_loading/icon.webp';

  // Loading screens
  static const String loadingHorizontal =
      '$_loading/Horizontal_Loadig_Screen.webp';
  static const String loadingVertical =
      '$_loading/Verical_Loading_Screen.webp';

  // Frame counts (files renamed to clean zero-padded sequence).
  static const int stayFrameCount = 97;
  static const int jumpFrameCount = 49;

  static List<String> stayFrames = List<String>.generate(
    stayFrameCount,
    (i) => 'assets/anim/stay/stay_${i.toString().padLeft(3, '0')}.webp',
  );

  static List<String> jumpFrames = List<String>.generate(
    jumpFrameCount,
    (i) => 'assets/anim/jump/jump_${i.toString().padLeft(3, '0')}.webp',
  );

  /// Static (non-animation) images to precache during loading.
  static List<String> get staticImages => [
        bgStart,
        bgLines,
        bgEnd,
        bgFull,
        barrier,
        tape,
        redCarpet,
        bush1,
        bush2,
        hatchDefault,
        hatchGold,
        ...cars,
        chicken,
        chickenDead,
        feathers,
        gameName,
        gameName2,
      ];
}
