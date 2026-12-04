import 'event_bus.dart';

class WebSocketRelay {
  WebSocketRelay(EventBus bus);

  bool get isRunning => false;
  int get port => 0;

  Future<int> start({int port = 0}) async => 0;

  Future<void> stop() async {}
}