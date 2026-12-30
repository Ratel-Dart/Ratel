import 'package:ratel/runtime.dart';

import 'note_repository.dart';
import 'note_service.dart';
import 'notes_controller.dart';
import 'retry_policy.dart';

abstract final class ValuesManifest {
  static const RatelManifest value = RatelManifest(
    controllers: [ControllerDefinition<NotesController>()],
    providers: [
      ProviderDefinition<NotesController>(
        create: _unused,
        dependencies: [DependencyDefinition<NoteService>()],
      ),
      ProviderDefinition<NoteService>(
        create: _unused,
        dependencies: [
          DependencyDefinition<RetryPolicy?>(),
          DependencyDefinition<NoteRepository>(),
          DependencyDefinition<String? Function()>(),
          DependencyDefinition<String? Function()>(),
        ],
      ),
      ProviderDefinition<RetryPolicy>(
        create: _unused,
        dependencies: [
          DependencyDefinition<int>(),
          DependencyDefinition<int>(),
        ],
      ),
      ProviderDefinition<NoteRepository>(
        create: _unused,
        dependencies: [DependencyDefinition<int>()],
      ),
    ],
  );

  static Never _unused(List<Object?> _) => throw UnimplementedError();
}
