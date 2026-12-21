import 'package:url_launcher/url_launcher.dart';

String intlPhone(String phone) {
  var d = phone.replaceAll(RegExp(r'[^0-9]'), '');
  if (d.startsWith('0')) d = '2$d';
  return d;
}

Future<bool> callPhone(String phone) =>
    launchUrl(Uri(scheme: 'tel', path: phone.replaceAll(' ', '')));

Future<bool> openWhatsApp(String phone, [String text = '']) {
  final uri = Uri.parse(
    'https://wa.me/${intlPhone(phone)}${text.isEmpty ? '' : '?text=${Uri.encodeComponent(text)}'}',
  );
  return launchUrl(uri, mode: LaunchMode.externalApplication);
}

Future<bool> openMap(String address) => launchUrl(
  Uri.parse(
    'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(address)}',
  ),
  mode: LaunchMode.externalApplication,
);

Future<bool> openWeb(String url) =>
    launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
