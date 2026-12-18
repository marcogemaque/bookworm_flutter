import 'package:flutter/material.dart';

import '../data_model/book.dart';
import '../database_helper.dart';
import 'edit_book_screen.dart';
import 'navigation_bar.dart';

typedef _Wish = ({String title, String author});

class WishlistPage extends StatefulWidget {
  const WishlistPage({super.key});

  @override
  State<WishlistPage> createState() => _WishlistPageState();
}

class _WishlistPageState extends State<WishlistPage> {
  final _db = DatabaseHelper.instance;
  late Future<List<Book>> _wishlist = _db.getWishlistBooks();

  @override
  void initState() {
    super.initState();
    _db.wishlistPromotions.addListener(_reload);
  }

  @override
  void dispose() {
    _db.wishlistPromotions.removeListener(_reload);
    super.dispose();
  }

  void _reload() {
    final books = _db.getWishlistBooks();
    setState(() {
      _wishlist = books;
    });
  }

  Future<void> _addToLibrary(Book book) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => EditBookDialog(book: book),
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Added to My Books')));
    }
  }

  Future<void> _addBook(BuildContext context) async {
    final form = GlobalKey<FormState>();
    var title = '';
    var author = '';
    final book = await showDialog<_Wish>(
      context: context,
      builder: (context) {
        void submit() {
          if (!form.currentState!.validate()) return;
          Navigator.pop(context, (title: title.trim(), author: author.trim()));
        }

        return AlertDialog(
          title: const Text('Add to wishlist'),
          scrollable: true,
          content: Form(
            key: form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  autofocus: true,
                  decoration: const InputDecoration(labelText: 'Book title'),
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  onChanged: (value) => title = value,
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Enter a book title'
                      : null,
                ),
                TextFormField(
                  decoration: const InputDecoration(labelText: 'Author'),
                  textCapitalization: TextCapitalization.words,
                  onChanged: (value) => author = value,
                  onFieldSubmitted: (_) => submit(),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(onPressed: submit, child: const Text('Add')),
          ],
        );
      },
    );
    if (book == null) return;
    try {
      await _db.insertBook(
        Book(
          title: book.title,
          authors: book.author.isEmpty ? null : [book.author],
          isWishlist: true,
          addedOnDate: DateTime.now(),
        ),
      );
      if (mounted) _reload();
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save the wishlist book.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      selectedIndex: 5,
      floatingActionButton: FloatingActionButton(
        onPressed: () => _addBook(context),
        tooltip: 'Add to wishlist',
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        child: const Icon(Icons.add),
      ),
      body: FutureBuilder<List<Book>>(
        future: _wishlist,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text('Could not load your wishlist.'));
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final books = snapshot.requireData;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            children: [
              const Text(
                'Wishlist',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              if (books.isEmpty) const Text('Tap + to add your first book.'),
              for (final book in books)
                WishlistCard(
                  title: book.title,
                  author: book.authors?.join(', ') ?? '',
                  onAdd: () => _addToLibrary(book),
                ),
            ],
          );
        },
      ),
    );
  }
}

class WishlistCard extends StatelessWidget {
  final String title;
  final String author;
  final VoidCallback onAdd;

  const WishlistCard({
    super.key,
    required this.title,
    required this.author,
    required this.onAdd,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12),
        leading: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: Colors.orange.shade50,
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Icon(Icons.book, color: Colors.orange),
        ),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        subtitle: author.isEmpty
            ? null
            : Text(
                author,
                style: TextStyle(color: Colors.grey.shade600, fontSize: 14),
              ),
        trailing: IconButton(
          tooltip: 'Add to My Books',
          icon: const Icon(Icons.library_add_outlined, color: Colors.orange),
          onPressed: onAdd,
        ),
      ),
    );
  }
}
