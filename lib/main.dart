import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  runApp(MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Заметки',
      theme: ThemeData(
          colorSchemeSeed: const Color(0xff3d51ba),
          scaffoldBackgroundColor: const Color(0xfff2f4fa)),
      home: NotesPage(prefs)));
}

class Note {
  String text;
  bool important;
  Note(this.text, [this.important = false]);
  Map<String, dynamic> toJson() => {'text': text, 'important': important};
}

class NotesPage extends StatefulWidget {
  final SharedPreferences prefs;
  const NotesPage(this.prefs, {super.key});
  @override
  State<NotesPage> createState() => _NotesPageState();
}

class _NotesPageState extends State<NotesPage> {
  late final notes = [
    for (final item in jsonDecode(widget.prefs.getString('notes') ?? '[]'))
      Note(item['text'], item['important'])
  ];

  void change(VoidCallback action) {
    setState(action);
    widget.prefs.setString('notes', jsonEncode(notes)).then((ok) {
      if (!ok && mounted)
        message('Не удалось сохранить изменения на устройстве');
    });
  }

  void message(String text, [SnackBarAction? action]) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(text), action: action));
  }

  Future<void> edit([Note? note]) async {
    final form = GlobalKey<FormState>();
    var value = note?.text ?? '';
    final result = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
                scrollable: true,
                title: Text(note == null ? 'Новая заметка' : 'Редактирование'),
                content: Form(
                    key: form,
                    child: TextFormField(
                        initialValue: value,
                        autofocus: true,
                        minLines: 4,
                        maxLines: 9,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(
                            hintText: 'Введите текст',
                            border: OutlineInputBorder()),
                        validator: (s) => s == null || s.trim().isEmpty
                            ? 'Введите текст заметки'
                            : null,
                        onChanged: (s) => value = s)),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Отмена')),
                  FilledButton(
                      onPressed: () {
                        if (form.currentState!.validate())
                          Navigator.pop(ctx, value.trim());
                      },
                      child: const Text('Сохранить'))
                ]));
    if (result == null || !mounted) return;
    change(() {
      if (note == null) {
        notes.insert(0, Note(result));
      } else {
        note.text = result;
      }
    });
  }

  void showText(String title, String text) {
    showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
                scrollable: true,
                title: Text(title),
                content: SelectableText(text),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Закрыть'))
                ]));
  }

  Widget swipe(Color color, Alignment alignment, IconData icon) => Container(
      alignment: alignment,
      padding: const EdgeInsets.symmetric(horizontal: 22),
      decoration:
          BoxDecoration(color: color, borderRadius: BorderRadius.circular(20)),
      child: Icon(icon, color: Colors.white));

  Widget card(Note note) {
    return Dismissible(
        key: ObjectKey(note),
        direction: DismissDirection.horizontal,
        background: swipe(
            const Color(0xff58678c), Alignment.centerLeft, Icons.star_outline),
        secondaryBackground: swipe(const Color(0xffc84549),
            Alignment.centerRight, Icons.delete_outline),
        confirmDismiss: (direction) async {
          if (direction == DismissDirection.endToStart) return true;
          change(() => note.important = false);
          return false;
        },
        onDismissed: (_) {
          final index = notes.indexOf(note);
          change(() => notes.remove(note));
          message(
              'Заметка удалена',
              SnackBarAction(
                  label: 'Вернуть',
                  onPressed: () => change(
                      () => notes.insert(index.clamp(0, notes.length), note))));
        },
        child: GestureDetector(
            onTap: () => showText(
                note.important ? 'Важная заметка' : 'Заметка', note.text),
            onDoubleTap: () => change(() => note.important = true),
            onLongPress: () => edit(note),
            child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                    color:
                        note.important ? const Color(0xffffedba) : Colors.white,
                    borderRadius: BorderRadius.circular(20)),
                child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                          child: Text(note.text,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style:
                                  const TextStyle(fontSize: 17, height: 1.45))),
                      if (note.important)
                        const Padding(
                            padding: EdgeInsets.only(left: 12),
                            child: Icon(Icons.star_rounded,
                                color: Color(0xffac6200),
                                semanticLabel: 'Важная'))
                    ]))));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: const Text('Заметки',
              style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
          actions: [
            IconButton(
                tooltip: 'Жесты',
                icon: const Icon(Icons.help_outline),
                onPressed: () => showText('Жесты',
                    'Нажмите, чтобы прочитать весь текст.\n\nНажмите дважды, чтобы отметить важное.\n\nУдерживайте карточку для правки.\n\nСмахните вправо, чтобы снять звезду, или влево, чтобы удалить заметку.'))
          ]),
      body: SafeArea(
          child: notes.isEmpty
              ? const Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.edit_note_rounded,
                      size: 72, color: Color(0xff4659ae)),
                  SizedBox(height: 12),
                  Text('Пока заметок нет',
                      style:
                          TextStyle(fontSize: 21, fontWeight: FontWeight.bold)),
                  SizedBox(height: 8),
                  Text('Нажмите «Создать», чтобы записать мысль')
                ]))
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 108),
                  itemCount: notes.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (_, i) => card(notes[i]))),
      floatingActionButton: FloatingActionButton.extended(
          onPressed: () => edit(),
          icon: const Icon(Icons.add),
          label: const Text('Создать')));
}
