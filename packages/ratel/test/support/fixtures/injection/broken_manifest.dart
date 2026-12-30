import 'package:ratel/runtime.dart';

import 'archive_controller.dart';
import 'note_archive.dart';
import 'note_repository.dart';
import 'note_service.dart';
import 'notes_controller.dart';
import 'retry_policy.dart';
import 'storage.dart';

abstract final class BrokenManifest {
  static const RatelManifest value = RatelManifest(
    controllers: [
      ControllerDefinition<NotesController>(),
      ControllerDefinition<ArchiveController>(),
      ControllerDefinition<DateTime>(),
    ],
    providers: [
      ProviderDefinition<NotesController>(
        create: _unused,
        dependencies: [DependencyDefinition<NoteService>()],
      ),
      ProviderDefinition<NoteService>(
        create: _unused,
        dependencies: [
          DependencyDefinition<NoteRepository>(),
          DependencyDefinition<Uri?>(),
          DependencyDefinition<RetryPolicy>(),
        ],
      ),
      ProviderDefinition<NoteRepository>(
        create: _unused,
        dependencies: [DependencyDefinition<Storage>()],
      ),
      ProviderDefinition<RetryPolicy>.unavailable('it is private'),
      ProviderDefinition<ArchiveController>(
        create: _unused,
        dependencies: [
          DependencyDefinition<NoteArchive>(),
          DependencyDefinition<Storage>(),
        ],
      ),
      ProviderDefinition<NoteArchive>(
        create: _unused,
        dependencies: [DependencyDefinition<ArchiveController>()],
      ),
    ],
  );

  static Never _unused(List<Object?> _) => throw UnimplementedError();
}
