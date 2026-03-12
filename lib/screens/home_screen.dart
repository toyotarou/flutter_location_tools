import 'dart:async';
import 'dart:io';

import 'package:background_task/background_task.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:permission_handler/permission_handler.dart';

import '../collections/geoloc.dart';
import '../extensions/extensions.dart';
import '../ripository/geolocs_repository.dart';
import '../ripository/isar_repository.dart';

@pragma('vm:entry-point')
void backgroundHandler(Location data) {
  // ignore: always_specify_types
  Future(() async {
    GeolocRepository().getRecentOneGeoloc().then((Geoloc? value) async {
      /////////////////////
      final DateTime now = DateTime.now();
      final DateFormat timeFormat = DateFormat('HH:mm:ss');
      final String currentTime = timeFormat.format(now);

      final Geoloc geoloc = Geoloc()
        ..date = DateTime.now().yyyymmdd
        ..time = currentTime
        ..latitude = data.lat.toString()
        ..longitude = data.lng.toString();
      /////////////////////

      bool isInsert = false;

      int secondDiff = 0;

      if (value != null) {
        secondDiff = DateTime.now()
            .difference(
              DateTime(
                value.date.split('-')[0].toInt(),
                value.date.split('-')[1].toInt(),
                value.date.split('-')[2].toInt(),
                value.time.split(':')[0].toInt(),
                value.time.split(':')[1].toInt(),
                value.time.split(':')[2].toInt(),
              ),
            )
            .inSeconds;
      } else {
        /// 初回
        isInsert = true;
      }

      if (secondDiff >= 60) {
        isInsert = true;
      }

      if (isInsert) {
        print('dddddddddd');
        print(geoloc);
        print('dddddddddd');

        await IsarRepository.configure();
        IsarRepository.isar.writeTxnSync(() => IsarRepository.isar.geolocs.putSync(geoloc));
      }
    });
  });
}

// ignore: unreachable_from_main
class HomeScreen extends StatefulWidget {
  // ignore: unreachable_from_main
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _locationText = '未取得';
  String _statusText = '-';
  late final StreamSubscription<Location> _locationSub;
  late final StreamSubscription<StatusEvent> _statusSub;

  @override
  void initState() {
    super.initState();

    _locationSub = BackgroundTask.instance.stream.listen((Location event) {
      setState(() {
        _locationText = '${DateTime.now()}: ${event.lat}, ${event.lng}';
      });
    });

    _statusSub = BackgroundTask.instance.status.listen((StatusEvent event) {
      setState(() {
        _statusText = 'status: ${event.status.value}, ${event.message ?? ''}';
      });
    });

    // ignore: always_specify_types
    Future(() async {
      final PermissionStatus result = await Permission.notification.request();
      if (Platform.isAndroid && result.isGranted) {
        await BackgroundTask.instance.setAndroidNotification(title: 'バックグラウンド処理', message: 'バックグラウンド処理を実行中');
      }
    });
  }

  @override
  void dispose() {
    _locationSub.cancel();
    _statusSub.cancel();
    super.dispose();
  }

  Future<void> _start() async {
    final PermissionStatus status = await Permission.location.request();
    final PermissionStatus statusAlways = await Permission.locationAlways.request();

    if (status.isGranted && statusAlways.isGranted) {
      await BackgroundTask.instance.start(
        androidDesiredAccuracy: AndroidDesiredAccuracy.priorityHighAccuracy,
      );
      setState(() => _locationText = '開始しました');
    } else {
      setState(() => _locationText = '位置情報の権限がありません\nlocation: $status\nlocationAlways: $statusAlways');
    }
  }

  Future<void> _stop() async {
    await BackgroundTask.instance.stop();
    setState(() => _locationText = '停止しました');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Location Tools')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Text(_locationText, textAlign: TextAlign.center),
              const SizedBox(height: 8),
              Text(_statusText, textAlign: TextAlign.center),

              const Spacer(),

              ElevatedButton(
                onPressed: () {
                  GeolocRepository().getAllIsarGeoloc().then((List<Geoloc>? value) {
                    if (value != null) {
                      value
                        ..sort((Geoloc a, Geoloc b) => '${a.date}_${a.time}'.compareTo('${b.date}_${b.time}'))
                        ..forEach((Geoloc element) {
                          print('${element.date}_${element.time}');
                        });
                    }
                  });
                },
                child: const Text('open'),
              ),
            ],
          ),
        ),
      ),
      persistentFooterButtons: <Widget>[
        FilledButton(onPressed: _start, child: const Text('Start')),
        const SizedBox(width: 8),
        FilledButton(onPressed: _stop, child: const Text('Stop')),
      ],
    );
  }
}
