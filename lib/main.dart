import 'dart:io';
import 'dart:ui';
import 'package:auto_size_text_plus/auto_size_text_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_file_dialog/flutter_file_dialog.dart';
import 'package:flutter_image_filters/flutter_image_filters.dart';
import 'package:path_provider/path_provider.dart';
import 'package:scroll_snap_list/scroll_snap_list.dart';
import 'dart:async';
import 'package:flutter/services.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';
import 'package:image/image.dart' as img;
import 'package:flutter_gpu_filters_interface/src/parameters/configuration_parameter.dart';
import 'package:flutter_gpu_filters_interface/src/parameters/range_number_parameter.dart';
import 'package:flutter_gpu_filters_interface/src/parameters/data_parameter.dart';
import 'package:flutter/services.dart';

// import 'package:sentry_flutter/sentry_flutter.dart';

class GrainFilmConfiguration extends ShaderConfiguration {
  final RangeNumberParameter _intensity;

  final ShaderRangeNumberParameter _grain;
  final ShaderRangeNumberParameter _time;

  final DataParameter _cubeData;

  GrainFilmConfiguration()
    : _intensity = ShaderRangeNumberParameter(
        'inputIntensity',
        'intensity',
        1.0,
        0,
        min: 0,
        max: 1,
      ),
      _grain = ShaderRangeNumberParameter(
        'grainAmount', // uniform name
        'grainAmount', // display name
        0.1,
        1, // default value
        min: 0.0, // minimum value
        max: 0.2, // maximum value
      ),
      _time = ShaderRangeNumberParameter(
        'timeAmount', // uniform name
        'timeAmount', // display name
        0.1,
        2, // default value
        min: 0,
        max: 2,
      ),
      _cubeData = ShaderTextureParameter('inputTextureCubeData', 'HALD LUT'),
      super([1.0, 0.01, 100]); // default values

  Future<void> setLutImage(Uint8List value) async {
    _cubeData.data = value;
    _cubeData.asset = null;
    _cubeData.file = null;
    await _cubeData.update(this);
  }

  Future<void> setLutAsset(String value) async {
    _cubeData.data = null;
    _cubeData.asset = value;
    _cubeData.file = null;
    await _cubeData.update(this);
  }

  Future<void> setLutFile(File value) async {
    _cubeData.data = null;
    _cubeData.asset = null;
    _cubeData.file = value;
    await _cubeData.update(this);
  }

  /// Updates the [intensity] value.
  ///
  /// The [value] must be in 0.0 and 1.0 range.
  set intensity(double value) {
    _intensity.value = value;
    _intensity.update(this);
  }

  // custom setter (optional)
  set grain(double value) {
    _grain.value = value;
    _grain.update(this);
  }

  set time(double value) {
    _time.value = value;
    _time.update(this);
  }

  // enlist all parameters
  @override
  List<ConfigurationParameter> get parameters => [
    _intensity,
    _grain,
    _time,
    _cubeData,
  ];
}

class NoneConfiguration extends ShaderConfiguration {
  NoneConfiguration() : super([]);

  // enlist all parameters
  @override
  List<ConfigurationParameter> get parameters => [];
}

main() {
  // await SentryFlutter.init((options) {
  //   options.dsn =
  //       'https://1eba2fae14e965f665cf8fccef26e90b@o4505759187992576.ingest.us.sentry.io/4509339394310144';
  //   options.sendDefaultPii = true;
  // }, appRunner: () => runApp(SentryWidget(child: FilmStockApp())));

  FlutterImageFilters.register<GrainFilmConfiguration>(
    () => FragmentProgram.fromAsset('shaders/hald_lookup.frag'),
  );
  // FlutterImageFilters.register<NoneConfiguration>(
  //   () => FragmentProgram.fromAsset('shaders/none.frag'),
  // );
  runApp(const FilmStockApp());
}

class FilmStockApp extends StatelessWidget {
  const FilmStockApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Film Stock Simulator',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.black),
        useMaterial3: true,
      ),
      home: const FilmStockScreen(),
    );
  }
}

Uint8List encodeImageInBackground(Map<String, dynamic> params) {
  final img.Image image = img.Image.fromBytes(
    width: params['width'],
    height: params['height'],
    bytes: params['bytes'],
    numChannels: 4,
  );

  final encoder = img.JpegEncoder();
  return Uint8List.fromList(encoder.encode(image)!);
}

class FilmStockScreen extends StatefulWidget {
  const FilmStockScreen({super.key});

  @override
  State<FilmStockScreen> createState() => _FilmStockScreenState();
}

class _FilmStockScreenState extends State<FilmStockScreen>
    with WidgetsBindingObserver {
  String? _selectedImage;
  TextureSource? texture;
  final List<Map<String, dynamic>> filmStocks = [
    {
      "name": "Agfa APX 100.png",
      "slug": "agfa-apx-100",
      "path": "assets/hald_clut/bw/Agfa/agfa-apx-100.png",
      "brand": "AGFA",
      "type": "APX 100",
      "alias": "APX",
      "number": "100",
      "misc": "",
      "variant": "",
    },
    {
      "name": "Agfa APX 25.png",
      "slug": "agfa-apx-25",
      "path": "assets/hald_clut/bw/Agfa/agfa-apx-25.png",
      "brand": "AGFA",
      "type": "APX 25",
      "alias": "APX",
      "number": "25",
      "misc": "",
      "variant": "",
    },
    {
      "name": "Fuji FP-3000b 1 --.png",
      "slug": "fuji-fp-3000b-1",
      "path": "assets/hald_clut/bw/Fuji/fuji-fp-3000b-1.png",
      "brand": "FUJI",
      "type": "FP-3000B 1 --",
      "alias": "FP",
      "number": "3000B",
      "misc": "",
      "variant": "1 --",
    },
    {
      "name": "Fuji FP-3000b 2 -.png",
      "slug": "fuji-fp-3000b-2",
      "path": "assets/hald_clut/bw/Fuji/fuji-fp-3000b-2.png",
      "brand": "FUJI",
      "type": "FP-3000B 2 -",
      "alias": "FP",
      "number": "3000B",
      "misc": "",
      "variant": "2 -",
    },
    {
      "name": "Fuji FP-3000b 3.png",
      "slug": "fuji-fp-3000b-3",
      "path": "assets/hald_clut/bw/Fuji/fuji-fp-3000b-3.png",
      "brand": "FUJI",
      "type": "FP-3000B 3",
      "alias": "FP",
      "number": "3000B",
      "misc": "",
      "variant": "3",
    },
    {
      "name": "Fuji FP-3000b 4 +.png",
      "slug": "fuji-fp-3000b-4",
      "path": "assets/hald_clut/bw/Fuji/fuji-fp-3000b-4.png",
      "brand": "FUJI",
      "type": "FP-3000B 4 +",
      "alias": "FP",
      "number": "3000B",
      "misc": "",
      "variant": "4 +",
    },
    {
      "name": "Fuji FP-3000b 5 ++.png",
      "slug": "fuji-fp-3000b-5",
      "path": "assets/hald_clut/bw/Fuji/fuji-fp-3000b-5.png",
      "brand": "FUJI",
      "type": "FP-3000B 5 ++",
      "alias": "FP",
      "number": "3000B",
      "misc": "",
      "variant": "5 ++",
    },
    {
      "name": "Fuji FP-3000b 6 +++.png",
      "slug": "fuji-fp-3000b-6",
      "path": "assets/hald_clut/bw/Fuji/fuji-fp-3000b-6.png",
      "brand": "FUJI",
      "type": "FP-3000B 6 +++",
      "alias": "FP",
      "number": "3000B",
      "misc": "",
      "variant": "6 +++",
    },
    {
      "name": "Fuji FP-3000b HC.png",
      "slug": "fuji-fp-3000b-hc",
      "path": "assets/hald_clut/bw/Fuji/fuji-fp-3000b-hc.png",
      "brand": "FUJI",
      "type": "FP-3000B HC",
      "alias": "FP",
      "number": "3000B",
      "misc": "HC",
      "variant": "",
    },
    {
      "name": "Fuji FP-3000b Negative 1 --.png",
      "slug": "fuji-fp-3000b-negative-1",
      "path": "assets/hald_clut/bw/Fuji/fuji-fp-3000b-negative-1.png",
      "brand": "FUJI",
      "type": "FP-3000B NEGATIVE 1 --",
      "alias": "FP",
      "number": "3000B",
      "misc": "NEGATIVE",
      "variant": "1 --",
    },
    {
      "name": "Fuji FP-3000b Negative 2 -.png",
      "slug": "fuji-fp-3000b-negative-2",
      "path": "assets/hald_clut/bw/Fuji/fuji-fp-3000b-negative-2.png",
      "brand": "FUJI",
      "type": "FP-3000B NEGATIVE 2 -",
      "alias": "FP",
      "number": "3000B",
      "misc": "NEGATIVE",
      "variant": "2 -",
    },
    {
      "name": "Fuji FP-3000b Negative 3.png",
      "slug": "fuji-fp-3000b-negative-3",
      "path": "assets/hald_clut/bw/Fuji/fuji-fp-3000b-negative-3.png",
      "brand": "FUJI",
      "type": "FP-3000B NEGATIVE 3",
      "alias": "FP",
      "number": "3000B",
      "misc": "NEGATIVE",
      "variant": "3",
    },
    {
      "name": "Fuji FP-3000b Negative 4 +.png",
      "slug": "fuji-fp-3000b-negative-4",
      "path": "assets/hald_clut/bw/Fuji/fuji-fp-3000b-negative-4.png",
      "brand": "FUJI",
      "type": "FP-3000B NEGATIVE 4 +",
      "alias": "FP",
      "number": "3000B",
      "misc": "NEGATIVE",
      "variant": "4 +",
    },
    {
      "name": "Fuji FP-3000b Negative 5 ++.png",
      "slug": "fuji-fp-3000b-negative-5",
      "path": "assets/hald_clut/bw/Fuji/fuji-fp-3000b-negative-5.png",
      "brand": "FUJI",
      "type": "FP-3000B NEGATIVE 5 ++",
      "alias": "FP",
      "number": "3000B",
      "misc": "NEGATIVE",
      "variant": "5 ++",
    },
    {
      "name": "Fuji FP-3000b Negative 6 +++.png",
      "slug": "fuji-fp-3000b-negative-6",
      "path": "assets/hald_clut/bw/Fuji/fuji-fp-3000b-negative-6.png",
      "brand": "FUJI",
      "type": "FP-3000B NEGATIVE 6 +++",
      "alias": "FP",
      "number": "3000B",
      "misc": "NEGATIVE",
      "variant": "6 +++",
    },
    {
      "name": "Fuji FP-3000b Negative Early.png",
      "slug": "fuji-fp-3000b-negative-early",
      "path": "assets/hald_clut/bw/Fuji/fuji-fp-3000b-negative-early.png",
      "brand": "FUJI",
      "type": "FP-3000B NEGATIVE EARLY",
      "alias": "FP",
      "number": "3000B",
      "misc": "NEGATIVE EARLY",
      "variant": "",
    },
    {
      "name": "Fuji Neopan 1600 1 -.png",
      "slug": "fuji-neopan-1600-1",
      "path": "assets/hald_clut/bw/Fuji/fuji-neopan-1600-1.png",
      "brand": "FUJI",
      "type": "NEOPAN 1600 1 -",
      "alias": "NEO",
      "number": "1600",
      "variant": "1 -",
    },
    {
      "name": "Fuji Neopan 1600 2.png",
      "slug": "fuji-neopan-1600-2",
      "path": "assets/hald_clut/bw/Fuji/fuji-neopan-1600-2.png",
      "brand": "FUJI",
      "type": "NEOPAN 1600 2",
      "alias": "NEO",
      "number": "1600",
      "variant": "2",
    },
    {
      "name": "Fuji Neopan 1600 3 +.png",
      "slug": "fuji-neopan-1600-3",
      "path": "assets/hald_clut/bw/Fuji/fuji-neopan-1600-3.png",
      "brand": "FUJI",
      "type": "NEOPAN 1600 3 +",
      "alias": "NEO",
      "number": "1600",
      "variant": "3 +",
    },
    {
      "name": "Fuji Neopan 1600 4 ++.png",
      "slug": "fuji-neopan-1600-4",
      "path": "assets/hald_clut/bw/Fuji/fuji-neopan-1600-4.png",
      "brand": "FUJI",
      "type": "NEOPAN 1600 4 ++",
      "alias": "NEO",
      "number": "1600",
      "variant": "4 ++",
    },
    {
      "name": "Fuji Neopan Acros 100.png",
      "slug": "fuji-neopan-acros-100",
      "path": "assets/hald_clut/bw/Fuji/fuji-neopan-acros-100.png",
      "brand": "FUJI",
      "type": "NEOPAN ACROS 100",
      "alias": "NEO",
      "number": "100",
      "misc": "ACROS",
      "variant": "",
    },
    {
      "name": "Ilford Delta 100.png",
      "slug": "ilford-delta-100",
      "path": "assets/hald_clut/bw/Ilford/ilford-delta-100.png",
      "brand": "ILFORD",
      "type": "DELTA 100",
      "alias": "DEL",
      "number": "100",
      "misc": "",
      "variant": "",
    },
    {
      "name": "Ilford Delta 3200 1 -.png",
      "slug": "ilford-delta-3200-1",
      "path": "assets/hald_clut/bw/Ilford/ilford-delta-3200-1.png",
      "brand": "ILFORD",
      "type": "DELTA 3200 1 -",
      "alias": "DEL",
      "number": "3200",
      "misc": "",
      "variant": "1 -",
    },
    {
      "name": "Ilford Delta 3200 2.png",
      "slug": "ilford-delta-3200-2",
      "path": "assets/hald_clut/bw/Ilford/ilford-delta-3200-2.png",
      "brand": "ILFORD",
      "type": "DELTA 3200 2",
      "alias": "DEL",
      "number": "3200",
      "misc": "",
      "variant": "2",
    },
    {
      "name": "Ilford Delta 3200 3 +.png",
      "slug": "ilford-delta-3200-3",
      "path": "assets/hald_clut/bw/Ilford/ilford-delta-3200-3.png",
      "brand": "ILFORD",
      "type": "DELTA 3200 3 +",
      "alias": "DEL",
      "number": "3200",
      "misc": "",
      "variant": "3 +",
    },
    {
      "name": "Ilford Delta 3200 4 ++.png",
      "slug": "ilford-delta-3200-4",
      "path": "assets/hald_clut/bw/Ilford/ilford-delta-3200-4.png",
      "brand": "ILFORD",
      "type": "DELTA 3200 4 ++",
      "alias": "DEL",
      "number": "3200",
      "misc": "",
      "variant": "4 ++",
    },
    {
      "name": "Ilford Delta 400.png",
      "slug": "ilford-delta-400",
      "path": "assets/hald_clut/bw/Ilford/ilford-delta-400.png",
      "brand": "ILFORD",
      "type": "DELTA 400",
      "alias": "DEL",
      "number": "400",
      "misc": "",
      "variant": "",
    },
    {
      "name": "Ilford FP4 Plus 125.png",
      "slug": "ilford-fp4-plus-125",
      "path": "assets/hald_clut/bw/Ilford/ilford-fp4-plus-125.png",
      "brand": "ILFORD",
      "type": "FP4 PLUS 125",
      "alias": "FP4",
      "number": "125",
      "misc": "PLUS",
      "variant": "",
    },
    {
      "name": "Ilford HP5 1 -.png",
      "slug": "ilford-hp5-1",
      "path": "assets/hald_clut/bw/Ilford/ilford-hp5-1.png",
      "brand": "ILFORD",
      "type": "HP5 1 -",
      "alias": "HP5",
      "number": "",
      "misc": "",
      "variant": "1 -",
    },
    {
      "name": "Ilford HP5 2.png",
      "slug": "ilford-hp5-2",
      "path": "assets/hald_clut/bw/Ilford/ilford-hp5-2.png",
      "brand": "ILFORD",
      "type": "HP5 2",
      "alias": "HP5",
      "number": "",
      "misc": "",
      "variant": "2",
    },
    {
      "name": "Ilford HP5 3 +.png",
      "slug": "ilford-hp5-3",
      "path": "assets/hald_clut/bw/Ilford/ilford-hp5-3.png",
      "brand": "ILFORD",
      "type": "HP5 3 +",
      "alias": "HP5",
      "number": "",
      "misc": "",
      "variant": "3 +",
    },
    {
      "name": "Ilford HP5 4 ++.png",
      "slug": "ilford-hp5-4",
      "path": "assets/hald_clut/bw/Ilford/ilford-hp5-4.png",
      "brand": "ILFORD",
      "type": "HP5 4 ++",
      "alias": "HP5",
      "number": "",
      "misc": "",
      "variant": "4 ++",
    },
    {
      "name": "Ilford HP5 Plus 400.png",
      "slug": "ilford-hp5-plus-400",
      "path": "assets/hald_clut/bw/Ilford/ilford-hp5-plus-400.png",
      "brand": "ILFORD",
      "type": "HP5 PLUS 400",
      "alias": "HP5",
      "number": "400",
      "misc": "PLUS",
      "variant": "",
    },
    {
      "name": "Ilford HPS 800.png",
      "slug": "ilford-hps-800",
      "path": "assets/hald_clut/bw/Ilford/ilford-hps-800.png",
      "brand": "ILFORD",
      "type": "HPS 800",
      "alias": "HPS",
      "number": "800",
      "misc": "",
      "variant": "",
    },
    {
      "name": "Ilford Pan F Plus 50.png",
      "slug": "ilford-pan-f-plus-50",
      "path": "assets/hald_clut/bw/Ilford/ilford-pan-f-plus-50.png",
      "brand": "ILFORD",
      "type": "PAN F PLUS 50",
      "alias": "PAN",
      "number": "50",
      "misc": "F PLUS",
      "variant": "",
    },
    {
      "name": "Ilford XP2.png",
      "slug": "ilford-xp2",
      "path": "assets/hald_clut/bw/Ilford/ilford-xp2.png",
      "brand": "ILFORD",
      "type": "XP2",
      "alias": "XP2",
      "number": "",
      "misc": "",
      "variant": "",
    },
    {
      "name": "Kodak BW 400 CN.png",
      "slug": "kodak-bw-400-cn",
      "path": "assets/hald_clut/bw/Kodak/kodak-bw-400-cn.png",
      "brand": "KODAK",
      "type": "BW 400 CN",
      "alias": "BW",
      "number": "400",
      "misc": "CN",
      "variant": "",
    },
    {
      "name": "Kodak HIE (HS Infra).png",
      "slug": "kodak-hie-hs-infra",
      "path": "assets/hald_clut/bw/Kodak/kodak-hie-hs-infra.png",
      "brand": "KODAK",
      "type": "HIE (HS INFRA)",
      "alias": "HIE",
      "number": "",
      "misc": "(HS INFRA)",
      "variant": "",
    },
    {
      "name": "Kodak T-Max 100.png",
      "slug": "kodak-t-max-100",
      "path": "assets/hald_clut/bw/Kodak/kodak-t-max-100.png",
      "brand": "KODAK",
      "type": "T-MAX 100",
      "alias": "TMAX",
      "number": "100",
      "misc": "",
      "variant": "",
    },
    {
      "name": "Kodak T-Max 400.png",
      "slug": "kodak-t-max-400",
      "path": "assets/hald_clut/bw/Kodak/kodak-t-max-400.png",
      "brand": "KODAK",
      "type": "T-MAX 400",
      "alias": "TMAX",
      "number": "400",
      "misc": "",
      "variant": "",
    },
    {
      "name": "Kodak TMAX 3200 1 -.png",
      "slug": "kodak-tmax-3200-1",
      "path": "assets/hald_clut/bw/Kodak/kodak-tmax-3200-1.png",
      "brand": "KODAK",
      "type": "TMAX 3200 1 -",
      "alias": "TMAX",
      "number": "3200",
      "misc": "",
      "variant": "1 -",
    },
    {
      "name": "Kodak TMAX 3200 2.png",
      "slug": "kodak-tmax-3200-2",
      "path": "assets/hald_clut/bw/Kodak/kodak-tmax-3200-2.png",
      "brand": "KODAK",
      "type": "TMAX 3200 2",
      "alias": "TMAX",
      "number": "3200",
      "misc": "",
      "variant": "2",
    },
    {
      "name": "Kodak TMAX 3200 3 Alt.png",
      "slug": "kodak-tmax-3200-3-alt",
      "path": "assets/hald_clut/bw/Kodak/kodak-tmax-3200-3-alt.png",
      "brand": "KODAK",
      "type": "TMAX 3200 3 ALT",
      "alias": "TMAX",
      "number": "3200",
      "misc": "",
      "variant": "3 ALT",
    },
    {
      "name": "Kodak TMAX 3200 4 +.png",
      "slug": "kodak-tmax-3200-4",
      "path": "assets/hald_clut/bw/Kodak/kodak-tmax-3200-4.png",
      "brand": "KODAK",
      "type": "TMAX 3200 4 +",
      "alias": "TMAX",
      "number": "3200",
      "misc": "",
      "variant": "4 +",
    },
    {
      "name": "Kodak TMAX 3200 5 ++.png",
      "slug": "kodak-tmax-3200-5",
      "path": "assets/hald_clut/bw/Kodak/kodak-tmax-3200-5.png",
      "brand": "KODAK",
      "type": "TMAX 3200 5 ++",
      "alias": "TMAX",
      "number": "3200",
      "misc": "",
      "variant": "5 ++",
    },
    {
      "name": "Kodak TRI-X 400 1 -.png",
      "slug": "kodak-tri-x-400-1",
      "path": "assets/hald_clut/bw/Kodak/kodak-tri-x-400-1.png",
      "brand": "KODAK",
      "type": "TRI-X 400 1 -",
      "alias": "TRIX",
      "number": "400",
      "misc": "",
      "variant": "1 -",
    },
    {
      "name": "Kodak TRI-X 400 2.png",
      "slug": "kodak-tri-x-400-2",
      "path": "assets/hald_clut/bw/Kodak/kodak-tri-x-400-2.png",
      "brand": "KODAK",
      "type": "TRI-X 400 2",
      "alias": "TRIX",
      "number": "400",
      "misc": "",
      "variant": "2",
    },
    {
      "name": "Kodak TRI-X 400 3 Alt.png",
      "slug": "kodak-tri-x-400-3-alt",
      "path": "assets/hald_clut/bw/Kodak/kodak-tri-x-400-3-alt.png",
      "brand": "KODAK",
      "type": "TRI-X 400 3 ALT",
      "alias": "TRIX",
      "number": "400",
      "misc": "",
      "variant": "3 ALT",
    },
    {
      "name": "Kodak TRI-X 400 4 +.png",
      "slug": "kodak-tri-x-400-4",
      "path": "assets/hald_clut/bw/Kodak/kodak-tri-x-400-4.png",
      "brand": "KODAK",
      "type": "TRI-X 400 4 +",
      "alias": "TRIX",
      "number": "400",
      "misc": "",
      "variant": "4 +",
    },
    {
      "name": "Kodak TRI-X 400 5 ++.png",
      "slug": "kodak-tri-x-400-5",
      "path": "assets/hald_clut/bw/Kodak/kodak-tri-x-400-5.png",
      "brand": "KODAK",
      "type": "TRI-X 400 5 ++",
      "alias": "TRIX",
      "number": "400",
      "misc": "",
      "variant": "5 ++",
    },
    {
      "name": "Polaroid 664.png",
      "slug": "polaroid-664",
      "path": "assets/hald_clut/bw/Polaroid/polaroid-664.png",
      "brand": "POLAROID",
      "type": "664",
      "alias": "664",
      "number": "",
      "misc": "",
      "variant": "",
    },
    {
      "name": "Polaroid 665 1 --.png",
      "slug": "polaroid-665-1",
      "path": "assets/hald_clut/bw/Polaroid/polaroid-665-1.png",
      "brand": "POLAROID",
      "type": "665 1 --",
      "alias": "664",
      "number": "",
      "misc": "",
      "variant": "1 --",
    },
    {
      "name": "Polaroid 665 2 -.png",
      "slug": "polaroid-665-2",
      "path": "assets/hald_clut/bw/Polaroid/polaroid-665-2.png",
      "brand": "POLAROID",
      "type": "665 2 -",
      "alias": "665",
      "number": "",
      "misc": "",
      "variant": "2 -",
    },
    {
      "name": "Polaroid 665 3.png",
      "slug": "polaroid-665-3",
      "path": "assets/hald_clut/bw/Polaroid/polaroid-665-3.png",
      "brand": "POLAROID",
      "type": "665 3",
      "alias": "665",
      "number": "",
      "misc": "",
      "variant": "3",
    },
    {
      "name": "Polaroid 665 4 +.png",
      "slug": "polaroid-665-4",
      "path": "assets/hald_clut/bw/Polaroid/polaroid-665-4.png",
      "brand": "POLAROID",
      "type": "665 4 +",
      "alias": "665",
      "number": "",
      "misc": "",
      "variant": "4 +",
    },
    {
      "name": "Polaroid 665 5 ++.png",
      "slug": "polaroid-665-5",
      "path": "assets/hald_clut/bw/Polaroid/polaroid-665-5.png",
      "brand": "POLAROID",
      "type": "665 5 ++",
      "alias": "665",
      "number": "",
      "misc": "",
      "variant": "5 ++",
    },
    {
      "name": "Polaroid 665 Negative 1 -.png",
      "slug": "polaroid-665-negative-1",
      "path": "assets/hald_clut/bw/Polaroid/polaroid-665-negative-1.png",
      "brand": "POLAROID",
      "type": "665 NEGATIVE 1 -",
      "alias": "665",
      "number": "",
      "misc": "NEGATIVE",
      "variant": "1 -",
    },
    {
      "name": "Polaroid 665 Negative 2.png",
      "slug": "polaroid-665-negative-2",
      "path": "assets/hald_clut/bw/Polaroid/polaroid-665-negative-2.png",
      "brand": "POLAROID",
      "type": "665 NEGATIVE 2",
      "alias": "665",
      "number": "",
      "misc": "NEGATIVE",
      "variant": "2",
    },
    {
      "name": "Polaroid 665 Negative 3 +.png",
      "slug": "polaroid-665-negative-3",
      "path": "assets/hald_clut/bw/Polaroid/polaroid-665-negative-3.png",
      "brand": "POLAROID",
      "type": "665 NEGATIVE 3 +",
      "alias": "665",
      "number": "",
      "misc": "NEGATIVE",
      "variant": "3 +",
    },
    {
      "name": "Polaroid 665 Negative HC.png",
      "slug": "polaroid-665-negative-hc",
      "path": "assets/hald_clut/bw/Polaroid/polaroid-665-negative-hc.png",
      "brand": "POLAROID",
      "type": "665 NEGATIVE HC",
      "alias": "665",
      "number": "",
      "misc": "NEGATIVE HC",
      "variant": "",
    },
    {
      "name": "Polaroid 667.png",
      "slug": "polaroid-667",
      "path": "assets/hald_clut/bw/Polaroid/polaroid-667.png",
      "brand": "POLAROID",
      "type": "667",
      "alias": "667",
      "number": "",
      "misc": "",
      "variant": "",
    },
    {
      "name": "Polaroid 672.png",
      "slug": "polaroid-672",
      "path": "assets/hald_clut/bw/Polaroid/polaroid-672.png",
      "brand": "POLAROID",
      "type": "672",
      "alias": "672",
      "number": "",
      "misc": "",
      "variant": "",
    },
    {
      "name": "Rollei IR 400.png",
      "slug": "rollei-ir-400",
      "path": "assets/hald_clut/bw/Rollei/rollei-ir-400.png",
      "brand": "ROLLEI",
      "type": "IR 400",
      "alias": "IR",
      "number": "400",
      "misc": "",
      "variant": "",
    },
    {
      "name": "Rollei Ortho 25.png",
      "slug": "rollei-ortho-25",
      "path": "assets/hald_clut/bw/Rollei/rollei-ortho-25.png",
      "brand": "ROLLEI",
      "type": "ORTHO 25",
      "alias": "ORT",
      "number": "25",
      "misc": "",
      "variant": "",
    },
    {
      "name": "Rollei Retro 100 Tonal.png",
      "slug": "rollei-retro-100-tonal",
      "path": "assets/hald_clut/bw/Rollei/rollei-retro-100-tonal.png",
      "brand": "ROLLEI",
      "type": "RETRO 100 TONAL",
      "alias": "RETRO",
      "number": "100",
      "misc": "TONAL",
      "variant": "",
    },
    {
      "name": "Rollei Retro 80s.png",
      "slug": "rollei-retro-80s",
      "path": "assets/hald_clut/bw/Rollei/rollei-retro-80s.png",
      "brand": "ROLLEI",
      "type": "RETRO 80S",
      "alias": "RETRO",
      "number": "80S",
      "misc": "",
      "variant": "",
    },
  ];
  int selectedIndex = 0;
  int intensityIndex = 20;

  final configuration = GrainFilmConfiguration();
  //final configuration = HALDLookupTableShaderConfiguration();

  bool showFilter = false;
  bool showRightSlider = false;
  bool showLeftSlider = false;

  late StreamSubscription _intentSub;
  final _sharedFiles = <SharedMediaFile>[];

  Timer? _longPressTimer;
  bool _isHolding = false;
  Offset _startPosition = Offset.zero;
  Timer? _intensitySliderTimer;

  GlobalKey<ScrollSnapListState> rightSliderKey = GlobalKey();
  GlobalKey<ScrollSnapListState> leftSliderKey = GlobalKey();

  double _dragOffset = 0.0;
  double _expandedHeight = 300.0;
  double _minHeight = 0.0;
  bool _isExpanded = false;

  String? _selectedName;

  bool isLoading = false;

  void _hideStatusBar() {
    SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.edgeToEdge,
      overlays: [SystemUiOverlay.bottom],
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _hideStatusBar();
    }
  }

  @override
  void initState() {
    super.initState();

    showFilter = false;

    _hideStatusBar();
    WidgetsBinding.instance.addObserver(this);

    // SystemChrome.setEnabledSystemUIMode(SystemUiMode.leanBack);
    // SystemChrome.setEnabledSystemUIMode(
    //   SystemUiMode.manual,
    //   overlays: [SystemUiOverlay.bottom],
    // );
    _applyFilter();

    _intentSub = ReceiveSharingIntent.instance.getMediaStream().listen(
      (value) {
        setState(() {
          _sharedFiles.clear();
          _sharedFiles.addAll(value);

          if (value.isNotEmpty) {
            _selectedImage = value.single.path;
            loadTexture().then((value) {
              showFilter = true;
              if (mounted) {
                setState(() {});
              }
            });
          }

          // print(_sharedFiles.map((f) => f.toMap()));
        });
      },
      onError: (err) {
        print("getIntentDataStream error: $err");
      },
    );

    // Get the media sharing coming from outside the app while the app is closed.
    ReceiveSharingIntent.instance.getInitialMedia().then((value) {
      setState(() {
        _sharedFiles.clear();
        _sharedFiles.addAll(value);
        // print(_sharedFiles.map((f) => f.toMap()));
        if (value.isNotEmpty) {
          _selectedImage = value.single.path;
          loadTexture().then((value) {
            showFilter = true;
            if (mounted) {
              setState(() {});
            }
          });
        }

        // Tell the library that we are done processing the intent.
        ReceiveSharingIntent.instance.reset();
      });
    });

    setState(() {});
  }

  @override
  void dispose() {
    configuration.dispose();
    //haldClut.dispose();
    super.dispose();
  }

  Future<void> loadTexture() async {
    if (_selectedImage != null) {
      texture = await TextureSource.fromFile(File(_selectedImage!));
    }
  }

  Map<String, String> parseFilmString(String input) {
    final filmRegex = RegExp(
      r'^([A-Za-z0-9\-]+)(?:[\s\-]+)?(?:([0-9]{2,3}))?(?:\s+(.*))?$',
    );

    final match = filmRegex.firstMatch(input.trim());

    if (match == null) {
      return {"alias": input, "number": "", "misc": ""};
    }

    String name = match.group(1) ?? '';
    String number = match.group(2) ?? '';
    String misc = match.group(3) ?? '';

    // Normalize alias
    String alias = name;

    // Special mappings
    if (name.toUpperCase() == "TRI-X") {
      alias = "TX";
    } else if (name.toUpperCase() == "T-MAX") {
      alias = "TM";
    }

    // Add Alt if needed
    if (misc.toUpperCase().contains("ALT")) {
      alias = "$alias-Alt";
    }

    return {"alias": alias, "number": number, "misc": misc.trim()};
  }

  Future<void> _pickImage() async {
    if (_isHolding) {
      return;
    }
    final result = await FilePicker.platform.pickFiles(
      type: FileType.image,
      allowMultiple: false,
    );

    try {
      if (result != null && result.files.single.path != null) {
        _selectedImage = result.files.single.path;
        _selectedName = result.files.single.name;
        await loadTexture();

        if (mounted) {
          setState(() {});
        }

        Future.delayed(Duration(milliseconds: 200), () {
          if (mounted) {
            setState(() {
              showFilter = true;
            });
          }
        });
        // _applyFilter();
      }
    } catch (e, t) {
      print(e);
      print(t);
    }
  }

  Future<void> _applyFilter() async {
    //if (_selectedImage == null) return;

    try {
      // print(filmStocks[selectedIndex]['path']);
      await configuration.setLutAsset(filmStocks[selectedIndex]['path']);

      final double timeNow =
          (DateTime.now().millisecondsSinceEpoch % 1000) / 1000.0;
      configuration.time = timeNow;
      configuration.grain = 0.2;

      configuration.update();

      // var filter = await loadImageFromAssets(filmStocks[selectedIndex]['path']);
      // resultImage = applyHaldClut(inputImage!, filter, 16);
      // setState(() {});
    } catch (e, t) {
      print(e);
      print(t);
    }
  }

  void _onFilterChange(int index) {
    setState(() {
      selectedIndex = index;
      _applyFilter();
    });
  }

  void _onIntesityChange(int index) {
    // _intensitySliderTimer?.cancel();
    // _intensitySliderTimer = Timer(Duration(seconds: 3), () {
    //   _
    // });
    intensityIndex = index;
    // configuration.intensity = (index + 1) / 20;
    configuration.intensity = (index + 1) / 20;
    configuration.update();

    //print("${(index + 1) / 20}");
    setState(() {});
  }

  Widget _buildListItem(BuildContext context, int index) {
    final isSelected = index == selectedIndex;
    //horizontal
    return Container(
      height: 150,
      width: 150,

      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          AnimatedContainer(
            //padding: EdgeInsets.only(top: isSelected ? 0 : 50),
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeInOut,
            height: isSelected ? 150 : 100,
            decoration: BoxDecoration(
              //border: Border.all(color: Colors.grey[700]!, width: 2),
              // color: Colors.grey[900],
              color: Colors.grey[100],
            ),
            child: Wrap(
              children: [
                Container(
                  width: 150,
                  height: 150,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.start,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        height: double.infinity,
                        color: Colors.grey[700],

                        padding: EdgeInsets.only(top: 6),
                        child: RotatedBox(
                          quarterTurns: -1,
                          child: AutoSizeText(
                            filmStocks[index]["brand"],
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.grey[100],
                            ),
                            textAlign: TextAlign.end,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Container(
                          height: 150,
                          child: Stack(
                            children: [
                              Wrap(
                                children: [
                                  Container(
                                    padding: EdgeInsets.all(2),
                                    child: Column(
                                      children: [
                                        AutoSizeText(
                                          filmStocks[index]['alias'],
                                          style: TextStyle(
                                            fontSize: 30,
                                            letterSpacing: 0,
                                            wordSpacing: 0,
                                            height: 0,
                                            // fontStyle: FontStyle.italic,
                                            fontWeight: FontWeight.w300,
                                          ),
                                          textAlign: TextAlign.start,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              Positioned(
                                top: 2,
                                right: 2,
                                child: Text(filmStocks[index]['number']),
                              ),

                              Positioned(
                                bottom: 0,
                                right: 0,
                                left: 0,
                                child: Padding(
                                  padding: EdgeInsets.all(2),
                                  child: AutoSizeText(
                                    "${filmStocks[index]['brand']} / ${filmStocks[index]['alias']} ${filmStocks[index]['number']}",
                                    maxLines: 1,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _onTapDown(TapDownDetails details) {
    //_startPosition = details.globalPosition;
    //_isHolding = true;
    // _longPressTimer = Timer(Duration(milliseconds: 100), () {
    //   _isHolding = true;
    // });
  }

  void _onPanUpdate(DragUpdateDetails details) {
    if (_isHolding) {
      return;
    }
    _isHolding = true;
    if (details.delta.dx > 1) {
      setState(() {
        if (!showRightSlider) {
          leftSliderKey.currentState?.focusToItem(intensityIndex);
          showLeftSlider = true;
        }
        showRightSlider = false;
      });
    } else if (details.delta.dx < -1) {
      setState(() {
        if (!showLeftSlider) {
          rightSliderKey.currentState?.focusToItem(intensityIndex);
          showRightSlider = true;
        }

        showLeftSlider = false;
      });
    } else if (details.delta.dy > 1) {
      setState(() {
        showFilter = false;
      });
    } else if (details.delta.dy < -1) {
      setState(() {
        showFilter = true;
      });
    }
    Future.delayed(Duration(milliseconds: 200), () {
      _isHolding = false;
    });
    // if (_isHolding) {
    //   final currentPosition = details.globalPosition;
    //   final dx = currentPosition.dx - _startPosition.dx;
    //   final dy = currentPosition.dy - _startPosition.dy;
    //   if (dx < -50) {
    //     // Swipe left
    //     print('Swipe left after long press');
    //     setState(() {
    //       showRightSlider = true;
    //     });
    //     _reset();
    //   } else if (dx > 50) {
    //     // Swipe left
    //     print('Swipe right after long press');
    //     if (showRightSlider) {
    //       setState(() {
    //         showRightSlider = false;
    //       });
    //     }
    //     _reset();
    //   }

    //   if (dy < -50) {
    //     setState(() {
    //       showFilter = true;
    //     });
    //     _reset();
    //   } else if (dy > 50) {
    //     if (showFilter) {
    //       setState(() {
    //         showFilter = false;
    //       });
    //     }
    //     _reset();
    //   }
    // }
  }

  void _onTapUp(TapUpDetails details) => _reset();
  void _onTapCancel() => _reset();

  void _reset() {
    _longPressTimer?.cancel();
    _longPressTimer = null;
    _isHolding = false;
    _startPosition = Offset.zero;
  }

  void _onVerticalDragUpdate(DragUpdateDetails details) {
    if (_selectedImage == null) {
      return;
    }
    setState(() {
      _dragOffset += details.delta.dy;
      _dragOffset = _dragOffset.clamp(_minHeight, _expandedHeight);
    });
  }

  void _onVerticalDragEnd(DragEndDetails details) {
    if (_selectedImage == null) {
      return;
    }
    if (_dragOffset >= 300) {
      // threshold to fully expand
      setState(() {
        _isExpanded = true;
        _dragOffset = _expandedHeight;
      });
      saveResult();
    } else {
      // retract back
      setState(() {
        _isExpanded = false;
        _dragOffset = _minHeight;
      });
    }
  }

  Future<void> saveResult() async {
    if (texture != null) {
      setState(() {
        isLoading = true;
      });
      //final image = await configuration.export(texture!, texture!.size);
      final image = await configuration.export(texture!, texture!.size);

      final bytes = await image.toByteData();
      final data = await compute(encodeImageInBackground, {
        'width': image.width,
        'height': image.height,
        'bytes': bytes!.buffer,
      });

      final params = SaveFileDialogParams(
        data: data,
        fileName: "stock-film-${_selectedName}",
      );
      // print(image.width);
      // print(image.height);

      // final directory = await getApplicationDocumentsDirectory();
      // final output = File('${directory.path}/result.jpeg');
      // final bytes = await image.toByteData();
      // final persistedImage = img.Image.fromBytes(
      //   width: image.width,
      //   height: image.height,
      //   bytes: bytes!.buffer,
      // );
      // img.JpegEncoder encoder = img.JpegEncoder();
      // final data = encoder.encode(persistedImage);
      // await output.writeAsBytes(data);
      // print(output.path);

      // final persistedImage = img.Image.fromBytes(
      //   width: image.width,
      //   height: image.height,
      //   bytes: bytes!.buffer,
      // );
      // img.JpegEncoder encoder = img.JpegEncoder();
      // final data = encoder.encode(persistedImage);

      // final params = SaveFileDialogParams(
      //   data: data,
      //   fileName: "stock-film-${_selectedName}.jpeg",
      // );
      final filePath = await FlutterFileDialog.saveFile(params: params);
      await Future.delayed(Duration(seconds: 1));
      setState(() {
        isLoading = false;
        _isExpanded = false;
        _dragOffset = 0;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    double screenWidth = MediaQuery.sizeOf(context).width;
    double screenHeight = MediaQuery.sizeOf(context).height;
    var top = MediaQuery.of(context).viewPadding.top;
    var bottom = MediaQuery.of(context).viewPadding.bottom;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(statusBarColor: Colors.transparent),
      child: Scaffold(
        backgroundColor: Colors.grey[900],
        body: Stack(
          children: [
            // Pull to expand container
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: AnimatedContainer(
                duration: Duration(milliseconds: 100),
                height: screenHeight - _dragOffset,
                child: Wrap(
                  children: [
                    Container(
                      height: screenHeight,
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: GestureDetector(
                              onTap: _pickImage,
                              onTapDown: _onTapDown,
                              onPanUpdate: _onPanUpdate,
                              // onVerticalDragUpdate: _onVerticalDragUpdate,
                              // onVerticalDragEnd: _onVerticalDragEnd,
                              onTapUp: _onTapUp,
                              // onTapCancel: _onTapCancel,
                              child: Wrap(
                                children: [
                                  Container(
                                    padding: EdgeInsets.all(6),
                                    height: screenHeight,
                                    width: double.infinity,
                                    color: Colors.grey[900],
                                    child:
                                        (_selectedImage != null &&
                                                texture != null)
                                            ? Center(
                                              child: Padding(
                                                padding: EdgeInsets.all(6),

                                                child: ImageShaderPreview(
                                                  texture: texture!,
                                                  configuration: configuration,
                                                  filterQuality:
                                                      FilterQuality.high,
                                                ),
                                              ),
                                            )
                                            : Center(
                                              child: Column(
                                                mainAxisAlignment:
                                                    MainAxisAlignment.center,
                                                children: [
                                                  Icon(
                                                    Icons.image,
                                                    size: 100,
                                                    color: Colors.grey[600],
                                                  ),
                                                  const SizedBox(height: 16),
                                                  const Text(
                                                    'Tap to select an image',
                                                    style: TextStyle(
                                                      color: Colors.grey,
                                                      fontSize: 18,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                  ),
                                ],
                              ),
                            ),
                          ),

                          Positioned(
                            bottom: bottom,
                            right: 0,
                            left: 0,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              curve: Curves.easeInOut,
                              height: showFilter ? 150 : 0,
                              width: double.infinity,
                              child: Wrap(
                                children: [
                                  Container(
                                    width: double.infinity,
                                    height: 150,
                                    child: ScrollSnapList(
                                      onItemFocus: _onFilterChange,
                                      updateOnScroll: true,
                                      itemSize: 150,
                                      itemBuilder: _buildListItem,
                                      itemCount: filmStocks.length,
                                      //dynamicItemSize: true,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),

                          //right slider
                          Positioned(
                            bottom: 150,
                            right: 0,
                            top: 150,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              curve: Curves.easeInOut,
                              width: showRightSlider ? 75 : 0,
                              // color: Colors.white.withAlpha(100),
                              decoration: const BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Colors.transparent,
                                    Colors.black54,
                                    Colors.transparent,
                                  ],
                                ),
                              ),
                              child: Wrap(
                                children: [
                                  Container(
                                    width: 75,
                                    height: screenHeight - 300,
                                    child: ScrollSnapList(
                                      key: rightSliderKey,
                                      onItemFocus: _onIntesityChange,
                                      updateOnScroll: true,
                                      itemSize: 50,
                                      scrollDirection: Axis.vertical,
                                      initialIndex: intensityIndex.toDouble(),
                                      itemBuilder: (
                                        BuildContext context,
                                        int index,
                                      ) {
                                        return Container(
                                          height: 50,
                                          width: 75,
                                          child: Center(
                                            child: Text(
                                              "$index",
                                              style: TextStyle(
                                                fontSize:
                                                    index == intensityIndex
                                                        ? 40
                                                        : 18,
                                                color: Colors.white.withAlpha(
                                                  index == intensityIndex
                                                      ? 255
                                                      : 100,
                                                ),
                                                fontWeight:
                                                    index == intensityIndex
                                                        ? FontWeight.bold
                                                        : FontWeight.w300,
                                              ),
                                            ),
                                          ),
                                        );
                                      },
                                      itemCount: 20,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),

                          //left slider
                          Positioned(
                            bottom: 150,
                            left: 0,
                            top: 150,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              curve: Curves.easeInOut,
                              width: showLeftSlider ? 75 : 0,
                              // color: Colors.white.withAlpha(100),
                              decoration: const BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Colors.transparent,
                                    Colors.black54,
                                    Colors.transparent,
                                  ],
                                ),
                              ),
                              child: Wrap(
                                children: [
                                  Container(
                                    width: 75,
                                    height: screenHeight - 300,
                                    child: ScrollSnapList(
                                      key: leftSliderKey,
                                      onItemFocus: _onIntesityChange,
                                      updateOnScroll: true,
                                      itemSize: 50,
                                      scrollDirection: Axis.vertical,
                                      initialIndex: intensityIndex.toDouble(),
                                      itemBuilder: (
                                        BuildContext context,
                                        int index,
                                      ) {
                                        return Container(
                                          height: 50,
                                          width: 75,
                                          child: Center(
                                            child: Text(
                                              "$index",
                                              style: TextStyle(
                                                fontSize:
                                                    index == intensityIndex
                                                        ? 40
                                                        : 18,
                                                color: Colors.white.withAlpha(
                                                  index == intensityIndex
                                                      ? 255
                                                      : 100,
                                                ),
                                                fontWeight:
                                                    index == intensityIndex
                                                        ? FontWeight.bold
                                                        : FontWeight.w300,
                                              ),
                                            ),
                                          ),
                                        );
                                      },
                                      itemCount: 20,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),

                          if (_selectedImage != null && texture != null) ...[
                            Positioned(
                              top: top,
                              left: 0,
                              child: Container(
                                color: Colors.grey[100],
                                width: screenWidth / 2,
                                height: 50,
                                padding: EdgeInsets.all(6),
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: AutoSizeText(
                                    "${filmStocks[selectedIndex]['type']}",
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w300,
                                    ),
                                  ),
                                ),
                              ),
                            ),

                            // Positioned(
                            //   top: 50,
                            //   left: 0,
                            //   child: Container(
                            //     width: 100,
                            //     color: Colors.grey[900],
                            //     height: 50,
                            //     padding: EdgeInsets.all(6),
                            //     child: Align(
                            //       alignment: Alignment.centerLeft,
                            //       child: AutoSizeText(
                            //         "INT : ${intensityIndex}",
                            //         style: TextStyle(
                            //           fontSize: 16,
                            //           color: Colors.grey[100],
                            //         ),
                            //       ),
                            //     ),
                            //   ),
                            // ),
                            Positioned(
                              top: top,
                              right: 0,
                              child: Container(
                                // color: Colors.grey[100],
                                // width: 100,
                                width: screenWidth / 2,
                                color: Colors.grey[900],
                                height: 50,
                                padding: EdgeInsets.symmetric(
                                  vertical: 6,
                                  horizontal: 8,
                                ),
                                child: Align(
                                  alignment: Alignment.centerRight,
                                  child: AutoSizeText(
                                    "${filmStocks[selectedIndex]['brand']}",
                                    style: TextStyle(
                                      fontSize: 24,
                                      color: Colors.grey[100],
                                      fontWeight: FontWeight.w300,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: AnimatedContainer(
                duration: Duration(milliseconds: 100),
                height: _dragOffset,
                color: Colors.grey[600],
                child: Center(
                  child: Text(
                    _dragOffset == _expandedHeight
                        ? "Release To Save!"
                        : "Pull To Save",
                    style: TextStyle(color: Colors.white, fontSize: 20),
                  ),
                ),
              ),
            ),

            Positioned(
              top: 0,
              left: 100,
              right: 100,
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onVerticalDragUpdate: _onVerticalDragUpdate,
                onVerticalDragEnd: _onVerticalDragEnd,
                child: Container(
                  height: screenHeight - 200,
                  width: double.infinity,
                ),
              ),
            ),

            if (isLoading)
              Positioned.fill(
                child: Container(
                  color: Colors.grey.withAlpha(100),
                  child: Center(child: CircularProgressIndicator()),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
