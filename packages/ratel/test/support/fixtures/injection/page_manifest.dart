import 'package:ratel/runtime.dart';

import 'note_page.dart';
import 'note_repository.dart';
import 'storage.dart';

abstract final class PageManifest {
  static const RatelManifest value = RatelManifest(
    controllers: [ControllerDefinition<NotePage>()],
    providers: [
      ProviderDefinition<NotePage>(
        create: _createNotePage,
        dependencies: [
          DependencyDefinition<String>(defaultValue: 'Notes'),
          DependencyDefinition<String?>(isOptional: true),
          DependencyDefinition<NoteRepository?>(isOptional: true),
        ],
      ),
      ProviderDefinition<NoteRepository>(
        create: _createNoteRepository,
        dependencies: [DependencyDefinition<Storage>()],
      ),
    ],
  );

  static NotePage _createNotePage(List<Object?> arguments) => NotePage(
        title: arguments[0] as String,
        footer: arguments[1] as String?,
        notes: arguments[2] as NoteRepository?,
      );

  static NoteRepository _createNoteRepository(List<Object?> arguments) =>
      NoteRepository(arguments[0] as Storage);
}
