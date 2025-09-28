import 'package:flutter/material.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../models/challenge.dart';
import '../../services/config_loader.dart';
import '../../state/gamification_provider.dart';
import 'challenge_detail_screen.dart';

class DiscoverScreen extends ConsumerStatefulWidget {
  final String? initialCategoryId; // optional: prioritize this category at top
  const DiscoverScreen({super.key, this.initialCategoryId});
  @override
  ConsumerState<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends ConsumerState<DiscoverScreen> {
  List<ChallengeCategory> cats = [];
  List<Challenge> challenges = [];
  bool loading = true;
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final res = await ConfigLoader.loadChallenges();
    cats = res.$1; challenges = res.$2; loading = false;
    // Preselect a default challenge for gamification if category hinted
    if (widget.initialCategoryId != null) {
      final items = challenges.where((c) => c.category == widget.initialCategoryId).toList();
      if (items.isNotEmpty) {
        ref.read(gamificationProvider.notifier).setCurrentChallenge(items.first.id);
      }
    }
    if (mounted) {
      setState(() {});
      // Ensure list is scrolled to top so selected category is visible immediately
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) {
          _scroll.jumpTo(0);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());
    // Reorder categories so initialCategoryId (if provided) appears first
    final orderedCats = [...cats];
    if (widget.initialCategoryId != null) {
      orderedCats.sort((a, b) {
        if (a.id == widget.initialCategoryId) return -1;
        if (b.id == widget.initialCategoryId) return 1;
        return 0;
      });
    }
    return ListView.builder(
      controller: _scroll,
      padding: const EdgeInsets.all(16),
      itemCount: orderedCats.length,
      itemBuilder: (_, i) {
        final cat = orderedCats[i];
        final items = challenges.where((c) => c.category == cat.id).toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(cat.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            if (items.isEmpty) const Text('No items yet (waiting for PDF seed).'),
            ...items.map((c) => _ChallengeTile(ch: c)),
            const SizedBox(height: 16),
          ],
        );
      },
    );
  }
}

class _ChallengeTile extends StatelessWidget {
  final Challenge ch;
  const _ChallengeTile({required this.ch});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        title: Text(ch.name),
        subtitle: Text(ch.description),
        trailing: Text(ch.difficulty),
        onTap: (){
          Navigator.of(context).push(MaterialPageRoute(builder: (_) => ChallengeDetailScreen(challenge: ch)));
        },
      ),
    );
  }
}