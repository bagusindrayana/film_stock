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

import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;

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
  FlutterImageFilters.register<GrainFilmConfiguration>(
    () => FragmentProgram.fromAsset('shaders/hald_lookup.frag'),
  );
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
  List<dynamic> filmStocks = [];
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
  bool _isLongPressActive = false;

  GlobalKey<ScrollSnapListState> rightSliderKey = GlobalKey();
  GlobalKey<ScrollSnapListState> leftSliderKey = GlobalKey();

  double _dragOffset = 0.0;
  double _expandedHeight = 300.0;
  double _minHeight = 0.0;
  bool _isExpanded = false;

  String? _selectedName;

  bool isLoading = false;

  // Filter dialog variables
  List<dynamic> filteredFilmStocks = [];
  String searchQuery = '';
  String filterType = 'all'; // 'all', 'bw', 'color'

  ScrollController scrollController = ScrollController();

  void _hideStatusBar() {
    SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.edgeToEdge,
      overlays: [SystemUiOverlay.bottom],
    );
  }

  Future<void> loadJson() async {
    // Load JSON as string
    String jsonString = await rootBundle.loadString(
      'assets/json/metadata.json',
    );

    // Decode to Map
    final data = jsonDecode(jsonString);

    setState(() {
      filmStocks = data;
      filteredFilmStocks = data; // Initialize filtered list
    });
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

    loadJson().then((_) {
      _applyFilter();
    });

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
    _longPressTimer?.cancel();
    _intensitySliderTimer?.cancel();
    _intentSub.cancel();
    WidgetsBinding.instance.removeObserver(this);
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
    if (_isHolding || _isLongPressActive) {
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

  void _onPanUpdate(DragUpdateDetails details) {
    if (_isHolding || _isLongPressActive) {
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
  }

  void _onTapUp(TapUpDetails details) => _reset();
  void _onTapCancel() => _reset();

  void _onLongPressStart(LongPressStartDetails details) {
    // Only allow long press if an image is selected and we're not already processing
    if (_selectedImage == null || isLoading || _isHolding) {
      return;
    }

    // Check if the press is in the center area of the screen
    final screenSize = MediaQuery.of(context).size;
    final centerX = screenSize.width / 2;
    final centerY = screenSize.height / 2;
    final pressX = details.localPosition.dx;
    final pressY = details.localPosition.dy;

    // Define center area (within 150px radius from center)
    final distanceX = (pressX - centerX).abs();
    final distanceY = (pressY - centerY).abs();
    final maxDistance = 150.0;

    if (distanceX < maxDistance && distanceY < maxDistance) {
      setState(() {
        _isLongPressActive = true;
      });

      _longPressTimer = Timer(Duration(milliseconds: 1000), () {
        if (_isLongPressActive && mounted && !isLoading) {
          _showSaveDialog();
        }
      });
    }
  }

  void _onLongPressEnd(LongPressEndDetails details) {
    _resetLongPress();
  }

  void _onLongPressCancel() {
    _resetLongPress();
  }

  void _resetLongPress() {
    _longPressTimer?.cancel();
    _longPressTimer = null;
    setState(() {
      _isLongPressActive = false;
    });
  }

  void _showSaveDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: Colors.grey[800],
          title: Text(
            'Save Filtered Image',
            style: TextStyle(color: Colors.white),
          ),
          content: Text(
            'Do you want to save the current filtered image?',
            style: TextStyle(color: Colors.grey[300]),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                _resetLongPress();
              },
              child: Text('Cancel', style: TextStyle(color: Colors.grey[400])),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                _resetLongPress();
                saveResult();
              },
              child: Text('Save', style: TextStyle(color: Colors.blue[300])),
            ),
          ],
        );
      },
    );
  }

  void _filterFilmStocks() {
    List<dynamic> filtered =
        filmStocks.where((stock) {
          final matchesSearch =
              stock['alias'].toString().toLowerCase().contains(
                searchQuery.toLowerCase(),
              ) ||
              stock['brand'].toString().toLowerCase().contains(
                searchQuery.toLowerCase(),
              ) ||
              stock['number'].toString().toLowerCase().contains(
                searchQuery.toLowerCase(),
              );

          final matchesType =
              filterType == 'all'
                  ? true
                  : filterType == 'bw'
                  ? stock['path'].toString().contains('bw')
                  : filterType == 'color'
                  ? !stock['path'].toString().contains('bw')
                  : true;

          return matchesSearch && matchesType;
        }).toList();

    setState(() {
      filteredFilmStocks = filtered;
    });
  }

  void _showFilterDialog() {
    // Reset filters
    searchQuery = '';
    filterType = 'all';
    filteredFilmStocks = List.from(filmStocks);

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return Dialog(
              backgroundColor: Colors.grey[900],
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(0),
              ),
              child: Container(
                width: MediaQuery.of(context).size.width * 0.9,
                height: MediaQuery.of(context).size.height * 0.7,
                padding: EdgeInsets.all(16),
                child: Column(
                  children: [
                    // Header
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Select Filter',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w300,
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.of(context).pop(),
                          icon: Icon(Icons.close, color: Colors.grey[400]),
                        ),
                      ],
                    ),
                    SizedBox(height: 12),

                    // Search bar
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.grey[800],
                        borderRadius: BorderRadius.circular(0),
                      ),
                      child: TextField(
                        style: TextStyle(color: Colors.white),
                        decoration: InputDecoration(
                          hintText: 'Search filters...',
                          hintStyle: TextStyle(color: Colors.grey[400]),
                          prefixIcon: Icon(
                            Icons.search,
                            color: Colors.grey[400],
                          ),
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                        ),
                        onChanged: (value) {
                          searchQuery = value;
                          _filterFilmStocks();
                          setDialogState(() {});
                        },
                      ),
                    ),
                    SizedBox(height: 12),

                    // Filter chips
                    Row(
                      children: [
                        _buildFilterChip('All', 'all', setDialogState),
                        SizedBox(width: 8),
                        _buildFilterChip('B&W', 'bw', setDialogState),
                        SizedBox(width: 8),
                        _buildFilterChip('Color', 'color', setDialogState),
                      ],
                    ),
                    SizedBox(height: 16),

                    // Filter list
                    Expanded(
                      child: ListView.builder(
                        itemCount: filteredFilmStocks.length,
                        itemBuilder: (context, index) {
                          final stock = filteredFilmStocks[index];
                          final isSelected =
                              selectedIndex == filmStocks.indexOf(stock);

                          return Container(
                            margin: EdgeInsets.only(bottom: 8),
                            decoration: BoxDecoration(
                              color:
                                  isSelected
                                      ? Colors.blue[800]
                                      : Colors.grey[800],
                              borderRadius: BorderRadius.circular(0),
                            ),
                            child: ListTile(
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 4,
                              ),
                              title: Text(
                                '${stock['brand']} ${stock['alias']} ${stock['number']}',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                  fontWeight:
                                      isSelected
                                          ? FontWeight.w500
                                          : FontWeight.w300,
                                ),
                              ),
                              subtitle: Text(
                                stock['type'],
                                style: TextStyle(
                                  color: Colors.grey[400],
                                  fontSize: 12,
                                ),
                              ),
                              trailing:
                                  isSelected
                                      ? Icon(
                                        Icons.check_circle,
                                        color: Colors.blue[300],
                                        size: 20,
                                      )
                                      : null,
                              onTap: () {
                                final originalIndex = filmStocks.indexOf(stock);

                                scrollController.animateTo(
                                  originalIndex * 150.0,
                                  duration: Duration(milliseconds: 500),
                                  curve: Curves.easeInOut,
                                );
                                // scrollController.jumpTo(originalIndex * 150.0);
                                //_onFilterChange(originalIndex);
                                Navigator.of(context).pop();
                              },
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildFilterChip(
    String label,
    String value,
    StateSetter setDialogState,
  ) {
    final isSelected = filterType == value;
    return GestureDetector(
      onTap: () {
        filterType = value;
        _filterFilmStocks();
        setDialogState(() {});
      },
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? Colors.blue[600] : Colors.grey[700],
          borderRadius: BorderRadius.circular(0),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: Colors.white,
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w500 : FontWeight.w300,
          ),
        ),
      ),
    );
  }

  void _reset() {
    _longPressTimer?.cancel();
    _longPressTimer = null;
    _isHolding = false;
    _startPosition = Offset.zero;
    setState(() {
      _isLongPressActive = false;
    });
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
                          //preview image
                          Positioned.fill(
                            child: GestureDetector(
                              onTap: _pickImage,
                              onPanUpdate: _onPanUpdate,
                              onTapUp: _onTapUp,
                              onLongPressStart: _onLongPressStart,
                              onLongPressEnd: _onLongPressEnd,
                              onLongPressCancel: _onLongPressCancel,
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

                          //bottom slider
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
                                      listController: scrollController,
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

                          //topbar
                          if (_selectedImage != null && texture != null) ...[
                            Positioned(
                              top: top,
                              left: 0,
                              child: GestureDetector(
                                onTap: _showFilterDialog,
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
                            ),
                            Positioned(
                              top: top,
                              right: 0,
                              child: GestureDetector(
                                onTap: _showFilterDialog,
                                child: Container(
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

            // Long press indicator
            if (_isLongPressActive)
              Positioned.fill(
                child: Container(
                  color: Colors.black.withAlpha(100),
                  child: Center(
                    child: Container(
                      padding: EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.grey[800],
                        borderRadius: BorderRadius.circular(0),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withAlpha(100),
                            blurRadius: 10,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 30,
                            height: 30,
                            child: CircularProgressIndicator(
                              strokeWidth: 3,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                Colors.blue[300]!,
                              ),
                            ),
                          ),
                          SizedBox(height: 16),
                          Text(
                            'Hold to Save...',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w300,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
