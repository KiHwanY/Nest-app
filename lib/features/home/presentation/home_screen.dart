import 'package:material_ui/material_ui.dart';

class HomeScreen extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Nest')),
      body: const Center(child: Text('우리 집 장보기와 가계부', key: Key('home.title'))),
    );
  }
}
