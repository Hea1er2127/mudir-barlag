import 'dart:io';

import 'package:args/args.dart';
import 'package:mudir_barlag_server/api.dart';
import 'package:mudir_barlag_server/db.dart';
import 'package:mudir_barlag_server/service.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as io;
import 'package:shelf_static/shelf_static.dart';

/// Mudir barlag exam server. Run it on one computer in the school network:
///
///   mudir_barlag_server --port 8080 --data exams.db --web web
///
/// Phones connect to http://<this computer's address>:8080. If the web admin
/// panel has been copied into the --web folder, open the same address in a
/// browser to use it.
Future<void> main(List<String> args) async {
  final parser = ArgParser()
    ..addOption('port', defaultsTo: '8080', help: 'Port to listen on')
    ..addOption('data', defaultsTo: 'exams.db', help: 'Database file')
    ..addOption('web', defaultsTo: 'web', help: 'Folder with the web admin panel (optional)')
    ..addFlag('help', abbr: 'h', negatable: false);
  final opts = parser.parse(args);
  if (opts['help'] as bool) {
    stdout.writeln(parser.usage);
    return;
  }

  final db = openExamDatabase(opts['data'] as String);
  final service = ExamService(db);
  final api = Api(service);

  final cascade = Cascade().add((Request r) {
    if (r.url.pathSegments.isNotEmpty && r.url.pathSegments.first == 'api') return api.call(r);
    return Response.notFound('');
  });
  final webDir = opts['web'] as String;
  final handler = Directory(webDir).existsSync()
      ? cascade.add(createStaticHandler(webDir, defaultDocument: 'index.html')).handler
      : cascade.handler;

  final port = int.parse(opts['port'] as String);
  final server = await io.serve(handler, InternetAddress.anyIPv4, port);
  server.autoCompress = true;

  stdout.writeln('Mudir barlag exam server is running. Database: ${File(opts['data'] as String).absolute.path}');
  final addresses = <String>[];
  for (final iface in await NetworkInterface.list(type: InternetAddressType.IPv4)) {
    for (final addr in iface.addresses) {
      addresses.add('http://${addr.address}:$port');
      stdout.writeln('  Server address for the app: ${addr.address}:$port   (${iface.name})');
    }
  }
  // Home and school networks first, for the QR cards.
  addresses.sort((a, b) => (a.startsWith('http://192.168.') ? 0 : 1) - (b.startsWith('http://192.168.') ? 0 : 1));
  service.addresses = addresses;
  if (Directory(webDir).existsSync()) stdout.writeln('  Admin panel in a browser: http://localhost:$port');
  stdout.writeln('Press Ctrl+C to stop.');
}
