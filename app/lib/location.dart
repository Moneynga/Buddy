import 'package:geolocator/geolocator.dart';

Future<Map<String, double>> locate() async {
  var p = await Geolocator.checkPermission();
  if (p == LocationPermission.denied) p = await Geolocator.requestPermission();
  if (p == LocationPermission.denied || p == LocationPermission.deniedForever) throw 'Allow location access to see nearby sellers';
  final at = await Geolocator.getCurrentPosition();
  return {'lat': at.latitude, 'lng': at.longitude};
}
