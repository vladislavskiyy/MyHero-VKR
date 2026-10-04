import 'package:cloud_functions/cloud_functions.dart';

import '../domain/models.dart';

abstract class AiService {
  Future<List<MicroStep>> decompose(
    String text,
    String clarification,
    String requestId,
  );
}

class FirebaseAiService implements AiService {
  FirebaseAiService(this.functions);
  final FirebaseFunctions functions;
  @override
  Future<List<MicroStep>> decompose(
    String text,
    String clarification,
    String requestId,
  ) async {
    final response = await functions
        .httpsCallable(
          'decomposeTask',
          options: HttpsCallableOptions(timeout: const Duration(seconds: 25)),
        )
        .call({
          'text': text,
          'clarification': clarification,
          'requestId': requestId,
        });
    final steps = response.data['steps'] as List;
    if (steps.isEmpty || steps.length > 10) {
      throw const FormatException('Некорректный ответ AI');
    }
    return steps.map((s) {
      final title = s['title'] as String;
      final minutes = s['minutes'] as int;
      if (title.trim().isEmpty ||
          title.length > 200 ||
          minutes < 5 ||
          minutes > 120) {
        throw const FormatException('Некорректный шаг');
      }
      return MicroStep(title, minutes);
    }).toList();
  }
}

class UnavailableAiService implements AiService {
  @override
  Future<List<MicroStep>> decompose(
    String text,
    String clarification,
    String requestId,
  ) async {
    throw StateError('В деморежиме AI не подключён. Добавьте шаги вручную.');
  }
}
