import 'package:ratel/runtime.dart';

import 'archive_controller.dart';
import 'note_archive.dart';
import 'note_repository.dart';
import 'note_service.dart';
import 'notes_controller.dart';
import 'retry_policy.dart';
import 'storage.dart';

abstract final class NotesManifest {
  static const RatelManifest value = RatelManifest(
    controllers: [
      ControllerDefinition<NotesController>(
        routes: [
          RouteDefinition<NotesController>(
            method: 'GET',
            path: '/notes/source',
            invoke: _source,
          ),
          RouteDefinition<NotesController>(
            method: 'GET',
            path: '/notes/service',
            invoke: _notesServiceId,
          ),
        ],
      ),
      ControllerDefinition<ArchiveController>(
        routes: [
          RouteDefinition<ArchiveController>(
            method: 'GET',
            path: '/archive/service',
            invoke: _archiveServiceId,
          ),
        ],
      ),
    ],
    providers: [
      ProviderDefinition<NotesController>(
        create: _createNotesController,
        dependencies: [DependencyDefinition<NoteService>()],
      ),
      ProviderDefinition<NoteService>(
        create: _createNoteService,
        dependencies: [
          DependencyDefinition<NoteRepository>(),
          DependencyDefinition<RetryPolicy>(defaultValue: RetryPolicy(5)),
          DependencyDefinition<NoteArchive?>(),
        ],
      ),
      ProviderDefinition<NoteRepository>(
        create: _createNoteRepository,
        dependencies: [DependencyDefinition<Storage>()],
      ),
      ProviderDefinition<RetryPolicy>.unavailable('it is private'),
      ProviderDefinition<NoteArchive>(
        create: _createNoteArchive,
        dependencies: [DependencyDefinition<NoteService>()],
      ),
      ProviderDefinition<ArchiveController>(
        create: _createArchiveController,
        dependencies: [DependencyDefinition<NoteArchive>()],
      ),
    ],
  );

  static Object? _source(NotesController controller, List<Object?> _) =>
      controller.source();

  static Object? _notesServiceId(NotesController controller, List<Object?> _) =>
      controller.serviceId();

  static Object? _archiveServiceId(
    ArchiveController controller,
    List<Object?> _,
  ) =>
      controller.serviceId();

  static NotesController _createNotesController(List<Object?> arguments) =>
      NotesController(arguments[0] as NoteService);

  static NoteService _createNoteService(List<Object?> arguments) => NoteService(
        arguments[0] as NoteRepository,
        retry: arguments[1] as RetryPolicy,
        archive: arguments[2] as NoteArchive?,
      );

  static NoteRepository _createNoteRepository(List<Object?> arguments) =>
      NoteRepository(arguments[0] as Storage);

  static NoteArchive _createNoteArchive(List<Object?> arguments) =>
      NoteArchive(arguments[0] as NoteService);

  static ArchiveController _createArchiveController(List<Object?> arguments) =>
      ArchiveController(arguments[0] as NoteArchive);
}
