// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format width=80

part of 'generation.dart';

// **************************************************************************
// Generator: WorkerGenerator 9.3.2 (Squadron 7.4.5)
// **************************************************************************

// dart format width=80
/// Command ids used in operations map
const int _$openId = 1;
const int _$pdfId = 2;
const int _$validateId = 3;

/// WorkerService operations for Generation
extension on Generation {
  OperationsMap _$getOperations() => OperationsMap({
    _$openId: ($req) async {
      final Map<String, dynamic> $res;
      try {
        final $dsr = _$Deser(contextAware: false);
        $res = await open($dsr.$0($req.args[0]), $dsr.$0($req.args[1]));
      } finally {}
      return $res;
    },
    _$pdfId: ($req) async {
      final Map<String, Uint8List> $res;
      try {
        final $dsr = _$Deser(contextAware: false);
        $res = await pdf(
          $dsr.$0($req.args[0]),
          $dsr.$0($req.args[1]),
          $dsr.$2($req.args[2]),
          $dsr.$3($req.args[3]),
        );
      } finally {}
      return $res;
    },
    _$validateId: ($req) {
      final $dsr = _$Deser(contextAware: false);
      return validate($dsr.$0($req.args[0]));
    },
  });
}

/// Invoker for Generation, implements the public interface to invoke the
/// remote service.
base mixin _$Generation$Invoker on Invoker implements Generation {
  @override
  Future<Map<String, dynamic>> open(String text, String name) async {
    final dynamic $res = await send(_$openId, args: [text, name]);
    try {
      final $dsr = _$Deser(contextAware: false);
      return $dsr.$2($res);
    } finally {}
  }

  @override
  Future<Map<String, Uint8List>> pdf(
    String path,
    String text,
    Map<String, dynamic> files,
    Uint8List font,
  ) async {
    final dynamic $res = await send(_$pdfId, args: [path, text, files, font]);
    try {
      final $dsr = _$Deser(contextAware: false);
      return $dsr.$4($res);
    } finally {}
  }

  @override
  Future<void> validate(String text) => send(_$validateId, args: [text]);
}

/// Facade for Generation, implements other details of the service unrelated to
/// invoking the remote service.
base mixin _$Generation$Facade implements Generation {}

/// WorkerClient for Generation
final class $Generation$Client extends WorkerClient
    with _$Generation$Invoker, _$Generation$Facade
    implements Generation {
  $Generation$Client(PlatformChannel channelInfo)
    : super(Channel.deserialize(channelInfo)!);
}

/// Local worker extension for Generation
extension $GenerationLocalWorkerExt on Generation {
  // Get a fresh local worker instance.
  LocalWorker<Generation> getLocalWorker([
    ExceptionManager? exceptionManager,
  ]) => LocalWorker.create(this, _$getOperations(), exceptionManager);
}

/// WorkerService class for Generation
base class _$Generation$WorkerService extends Generation
    implements WorkerService {
  _$Generation$WorkerService() : super();

  @override
  OperationsMap get operations => _$getOperations();
}

/// Service initializer for Generation
WorkerService $GenerationInitializer(WorkerRequest $req) =>
    _$Generation$WorkerService();

/// Worker for Generation
base class GenerationWorker extends Worker
    with _$Generation$Invoker, _$Generation$Facade
    implements Generation {
  // ignore: use_super_parameters
  GenerationWorker({
    PlatformThreadHook? threadHook,
    ExceptionManager? exceptionManager,
  }) : super(
         $GenerationActivator(Squadron.platformType),
         threadHook: threadHook,
         exceptionManager: exceptionManager,
       );

  // ignore: use_super_parameters
  GenerationWorker.js({
    PlatformThreadHook? threadHook,
    ExceptionManager? exceptionManager,
  }) : super(
         $GenerationActivator(SquadronPlatformType.js),
         threadHook: threadHook,
         exceptionManager: exceptionManager,
       );

  // ignore: use_super_parameters
  GenerationWorker.wasm({
    PlatformThreadHook? threadHook,
    ExceptionManager? exceptionManager,
  }) : super(
         $GenerationActivator(SquadronPlatformType.wasm),
         threadHook: threadHook,
         exceptionManager: exceptionManager,
       );

  @override
  List? getStartArgs() => null;
}

final class _$Deser extends MarshalingContext {
  _$Deser({super.contextAware});
  late final $0 = value<String>();
  late final $1 = value<Object>();
  late final $2 = nmap<String, Object>(kcast: $0, vcast: $1);
  late final $3 = value<Uint8List>();
  late final $4 = map<String, Uint8List>(kcast: $0, vcast: $3);
}
