import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'package:iconsax/iconsax.dart';
import 'app_theme.dart';
import 'ride_service.dart';
import 'ride_status_screen.dart';
import 'ride_history_screen.dart';
import 'ui_helper.dart';
import 'app_bottom_bar.dart';

class TransportPassengerScreen extends StatefulWidget {
  const TransportPassengerScreen({super.key});
  @override
  State<TransportPassengerScreen> createState() =>
      _TransportPassengerScreenState();
}

class _TransportPassengerScreenState extends State<TransportPassengerScreen> {
  final _ride = RideService();
  final _destCtrl = TextEditingController();
  GoogleMapController? _map;
  bool _isMapReady = false;
  bool _loading = false;
  bool _searching = false;
  bool _locating = false;

  LatLng _pickup = const LatLng(1.8596, 103.0763); // UTHM default
  String _pickupAddress = 'Finding your location...';
  LatLng? _dropoff;
  String _dropoffLabel = '';
  double? _distanceKm;
  int? _etaMin;
  double? _fareRm;

  final Set<Marker> _markers = {};
  final Set<Polyline> _lines = {};

  @override
  void initState() {
    super.initState();
    _locateMe();
  }

  @override
  void dispose() {
    _isMapReady = false;
    _map = null;
    _destCtrl.dispose();
    super.dispose();
  }

  bool get _canUseMap => mounted && _isMapReady && _map != null;

  /// Get the REAL device location with proper checks.
  /// Note: emulators report a fake location (Googleplex) unless you set
  /// one in Extended Controls > Location. Real phones report real GPS.
  Future<void> _locateMe() async {
    setState(() => _locating = true);
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content:
                  Text('Turn on Location/GPS in your phone settings.')));
        }
      } else {
        var perm = await Geolocator.checkPermission();
        if (perm == LocationPermission.denied) {
          perm = await Geolocator.requestPermission();
        }
        if (perm == LocationPermission.denied ||
            perm == LocationPermission.deniedForever) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                content: Text(
                    'Location permission denied. Using campus default.')));
          }
        } else {
          final pos = await Geolocator.getCurrentPosition(
            locationSettings:
                const LocationSettings(accuracy: LocationAccuracy.high),
          );
          _pickup = LatLng(pos.latitude, pos.longitude);
        }
      }
    } catch (_) {}
    if (!mounted) return;
    await _setPickupAddress();
    if (!mounted) return;
    if (_dropoff != null) _computeEta();
    _refreshMarkers();
    if (_canUseMap) {
      _map!.animateCamera(CameraUpdate.newLatLngZoom(_pickup, 16));
    }
    setState(() => _locating = false);
  }

  Future<void> _setPickupAddress() async {
    try {
      final m = await placemarkFromCoordinates(
        _pickup.latitude,
        _pickup.longitude,
      );
      if (m.isNotEmpty) {
        _pickupAddress =
            '${m.first.street ?? m.first.name ?? ''}, ${m.first.locality ?? ''}';
      }
    } catch (_) {
      _pickupAddress = 'My location';
    }
  }

  Future<void> _searchDestination() async {
    final q = _destCtrl.text.trim();
    if (q.isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() => _searching = true);
    try {
      final results = await locationFromAddress(q);
      if (results.isEmpty) throw 'Address not found';
      if (!mounted) return;
      _dropoff = LatLng(results.first.latitude, results.first.longitude);
      _dropoffLabel = q;
      _computeEta();
      _refreshMarkers();
      await _fitBounds();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not find "$q". Try again.')),
        );
      }
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  void _computeEta() {
    if (_dropoff == null) return;
    final meters = Geolocator.distanceBetween(
      _pickup.latitude,
      _pickup.longitude,
      _dropoff!.latitude,
      _dropoff!.longitude,
    );
    _distanceKm = meters / 1000;
    _etaMin = (_distanceKm! / 30 * 60).ceil(); // assume 30 km/h
    _fareRm = RideService.estimateFare(_distanceKm!);
  }

  void _refreshMarkers() {
    _markers
      ..clear()
      ..add(
        Marker(
          markerId: const MarkerId('pickup'),
          position: _pickup,
          infoWindow: const InfoWindow(title: 'Pickup'),
          icon: BitmapDescriptor.defaultMarkerWithHue(
            BitmapDescriptor.hueGreen,
          ),
        ),
      );
    _lines.clear();
    if (_dropoff != null) {
      _markers.add(
        Marker(
          markerId: const MarkerId('dropoff'),
          position: _dropoff!,
          infoWindow: InfoWindow(title: 'Destination', snippet: _dropoffLabel),
        ),
      );
      _lines.add(
        Polyline(
          polylineId: const PolylineId('route'),
          points: [_pickup, _dropoff!],
          width: 4,
          color: AppColors.accent,
        ),
      );
    }
  }

  Future<void> _fitBounds() async {
    if (!_canUseMap || _dropoff == null) return;
    final sw = LatLng(
      _pickup.latitude < _dropoff!.latitude
          ? _pickup.latitude
          : _dropoff!.latitude,
      _pickup.longitude < _dropoff!.longitude
          ? _pickup.longitude
          : _dropoff!.longitude,
    );
    final ne = LatLng(
      _pickup.latitude > _dropoff!.latitude
          ? _pickup.latitude
          : _dropoff!.latitude,
      _pickup.longitude > _dropoff!.longitude
          ? _pickup.longitude
          : _dropoff!.longitude,
    );
    try {
      await _map!.animateCamera(
        CameraUpdate.newLatLngBounds(
          LatLngBounds(southwest: sw, northeast: ne),
          90,
        ),
      );
    } catch (_) {}
  }

  Future<void> _book() async {
    if (!await requireCompleteProfile(context)) return;
    if (!mounted) return;
    if (_dropoff == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Search and pick a destination first.')),
      );
      return;
    }
    setState(() => _loading = true);
    try {
      final rideId = await _ride.requestRide(
        pickup: _pickup,
        pickupAddress: _pickupAddress,
        dropoff: _dropoff!,
        destination: _dropoffLabel,
        distanceKm: _distanceKm,
        fareRm: _fareRm,
      );
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => RideStatusScreen(rideId: rideId)),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      bottomNavigationBar: const AppBottomBar(current: AppTab.none),
      appBar: AppBar(
        title: const Text('Book a Ride'),
        actions: [
          IconButton(
            tooltip: 'Ride History',
            icon: const Icon(Icons.history),
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const RideHistoryScreen())),
          ),
        ],
      ),
      body: Stack(
        children: [
          GoogleMap(
            initialCameraPosition: CameraPosition(target: _pickup, zoom: 15),
            myLocationEnabled: true,
            myLocationButtonEnabled: false,
            zoomControlsEnabled: false,
            markers: _markers,
            polylines: _lines,
            onMapCreated: (c) {
              if (!mounted) return;
              _map = c;
              _isMapReady = true;
              _refreshMarkers();
              setState(() {});
            },
          ),

          // ---------- SEARCH CARD ----------
          Positioned(
            top: 14,
            left: 14,
            right: 14,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.12),
                    blurRadius: 14,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: Colors.green.withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Iconsax.gps,
                            color: Colors.green, size: 16),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _pickupAddress,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 13, fontWeight: FontWeight.w500),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Refresh my location',
                        iconSize: 18,
                        icon: _locating
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2))
                            : const Icon(Icons.my_location,
                                color: AppColors.accent),
                        onPressed: _locating ? null : _locateMe,
                      ),
                    ],
                  ),
                  Divider(height: 1, color: Colors.grey.shade200),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: Colors.red.withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Iconsax.flag,
                            color: Colors.red, size: 16),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _destCtrl,
                          textInputAction: TextInputAction.search,
                          onSubmitted: (_) => _searchDestination(),
                          style: GoogleFonts.plusJakartaSans(fontSize: 13.5),
                          decoration: InputDecoration(
                            hintText: 'Where do you want to go?',
                            hintStyle: GoogleFonts.plusJakartaSans(
                                fontSize: 13.5, color: AppColors.grey),
                            filled: false,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                          ),
                        ),
                      ),
                      _searching
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child:
                                  CircularProgressIndicator(strokeWidth: 2),
                            )
                          : IconButton(
                              iconSize: 20,
                              icon: const ImageIcon(
                                  AssetImage('assets/images/search.png'),
                                  color: AppColors.accent),
                              onPressed: _searchDestination,
                            ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // ---------- BOTTOM PANEL: trip summary + button ----------
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(26)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.12),
                    blurRadius: 16,
                    offset: const Offset(0, -4),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_dropoff != null) ...[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _tripStat(Iconsax.routing, 'Distance',
                            '${_distanceKm!.toStringAsFixed(1)} km'),
                        _vDivider(),
                        _tripStat(Iconsax.clock, 'Time', '~$_etaMin min'),
                        _vDivider(),
                        _tripStat(Iconsax.money_3, 'Fare',
                            'RM ${_fareRm!.toStringAsFixed(2)}',
                            highlight: true),
                      ],
                    ),
                    const SizedBox(height: 16),
                  ],
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: ElevatedButton(
                      onPressed: _loading ? null : _book,
                      child: _loading
                          ? const SizedBox(
                              height: 22,
                              width: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(
                              _dropoff == null
                                  ? 'SET DESTINATION FIRST'
                                  : 'REQUEST RIDE',
                              style: GoogleFonts.plusJakartaSans(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.5),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tripStat(IconData icon, String label, String value,
      {bool highlight = false}) {
    return Column(
      children: [
        Icon(icon,
            size: 20, color: highlight ? AppColors.accent : AppColors.grey),
        const SizedBox(height: 4),
        Text(label,
            style: GoogleFonts.plusJakartaSans(fontSize: 10, color: AppColors.grey)),
        Text(value,
            style: GoogleFonts.plusJakartaSans(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: highlight ? AppColors.accent : AppColors.text)),
      ],
    );
  }

  Widget _vDivider() =>
      Container(width: 1, height: 34, color: Colors.grey.shade200);
}
