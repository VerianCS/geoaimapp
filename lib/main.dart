import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:file_picker/file_picker.dart';

import 'src/providers/service_providers.dart';
import 'src/providers/theme_provider.dart';
import 'src/widgets/search_drawer.dart';
import 'src/widgets/map_viewer.dart';
import 'src/widgets/splash_screen.dart';
import 'src/widgets/theme_toggle_switch.dart';
import 'src/widgets/responsive_layout.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  final container = ProviderContainer();
  await container.read(tileCacheServiceProvider).init();

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const MyApp(),
    ),
  );
}

class MyApp extends ConsumerStatefulWidget {
  const MyApp({super.key});

  @override
  ConsumerState<MyApp> createState() => _MyAppState();
}

class _MyAppState extends ConsumerState<MyApp> {
  bool _showSplash = true;

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp(
      title: 'GeoAim - Map',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeMode,
      home: _showSplash 
          ? SplashScreen(onFinish: () => setState(() => _showSplash = false))
          : const MyHomePage(title: 'GeoAim Map'),
    );
  }
}

class MyHomePage extends ConsumerStatefulWidget {
  const MyHomePage({super.key, required this.title});

  final String title;

  @override
  ConsumerState<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends ConsumerState<MyHomePage> {
  final MapController _mapController = MapController();
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  LatLng? _selectedLocation;

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  void _onLocationSelected(double lat, double lon) {
    final dest = LatLng(lat, lon);
    setState(() {
      _selectedLocation = dest;
    });

    final mbtilesService = ref.read(mbtilesServiceProvider);
    if (mbtilesService.isOpen && mbtilesService.bounds != null) {
      if (!mbtilesService.bounds!.contains(dest)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Warning: This location is outside the loaded offline map bounds.'),
            backgroundColor: Colors.orange,
          ),
        );
      }
    }

    // MapViewer detects the selectedLocation change and animate-moves to it
  }

  Future<void> _pickMbtiles() async {
    try {
      final res = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['mbtiles'],
      );

      if (res == null || res.files.isEmpty) return;

      final path = res.files.single.path;
      if (path == null) return;

      final mbtilesService = ref.read(mbtilesServiceProvider);
      setState(() {
        mbtilesService.open(path);
      });
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Loaded: ${res.files.single.name}')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to open MBTiles: $e')),
        );
      }
    }
  }

  void _closeMbtiles() {
    ref.read(mbtilesServiceProvider).close();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final mbtilesService = ref.watch(mbtilesServiceProvider);
    final themeMode = ref.watch(themeModeProvider);
    final isWide = ResponsiveLayout.showSidePanel(context);

    final themeToggle = ThemeToggleSwitch(
      isDarkMode: themeMode == ThemeMode.dark,
      onToggle: () {
        ref.read(themeModeProvider.notifier).state =
            themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
      },
    );

    final drawerContent = SearchDrawer(
      geocodingService: ref.watch(geocodingServiceProvider),
      isUsingMbtiles: mbtilesService.isOpen,
      isEmbedded: isWide,
      onLocationSelected: (lat, lon) {
        _onLocationSelected(lat, lon);
        if (!isWide) Navigator.of(context).pop();
      },
      onPickMbtiles: _pickMbtiles,
      onCloseMbtiles: _closeMbtiles,
      themeToggle: themeToggle,
    );

    final mapBody = MapViewer(
      mapController: _mapController,
      mbtilesService: mbtilesService,
      geocodingService: ref.watch(geocodingServiceProvider),
      selectedLocation: _selectedLocation,
      onLocationSelected: _onLocationSelected,
      onMenuTap: isWide ? null : () => _scaffoldKey.currentState?.openDrawer(),
    );

    // ── Expanded: persistent side panel + map ──
    if (isWide) {
      return Scaffold(
        key: _scaffoldKey,
        body: Row(
          children: [
            SizedBox(
              width: ResponsiveLayout.drawerWidth(context),
              child: drawerContent,
            ),
            const VerticalDivider(width: 1, thickness: 1),
            Expanded(child: mapBody),
          ],
        ),
      );
    }

    // ── Compact / Medium: drawer + full-width map ──
    return Scaffold(
      key: _scaffoldKey,
      extendBodyBehindAppBar: true,
      drawer: drawerContent,
      body: mapBody,
    );
  }
}
