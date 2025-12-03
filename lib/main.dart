import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'dart:async';

// ======================================================================
// 1. MODEL & REPOSITORY (Stratul de Date - Vezi Cap 4 & 5)
// ======================================================================

class Book {
  final String id;
  final String title;
  final String author;

  Book({required this.id, required this.title, required this.author});
}

class BookRepository {
  // Simulăm un apel de rețea (Capitolul 8.4)
  Future<List<Book>> fetchBooks() async {
    await Future.delayed(const Duration(seconds: 2)); // Întârziere artificială
    
    // Putem simula și o eroare random
    // if (DateTime.now().second % 5 == 0) throw Exception("Eroare de rețea!");

    return [
      Book(id: '1', title: 'Maitreyi', author: 'Mircea Eliade'),
      Book(id: '2', title: 'Ion', author: 'Liviu Rebreanu'),
      Book(id: '3', title: 'Ultima noapte de dragoste', author: 'Camil Petrescu'),
      Book(id: '4', title: 'Moromeții', author: 'Marin Preda'),
    ];
  }
}

// ======================================================================
// 2. CUBIT - Gestionarea Favoritelor (Concept simplificat - Vezi 8.2.1)
// Cubit-ul expune FUNCȚII (toggleFavorite) și emite STĂRI (Lista de cărți)
// ======================================================================

class FavoritesCubit extends Cubit<List<Book>> {
  FavoritesCubit() : super([]); // Starea inițială este o listă goală

  void toggleFavorite(Book book) {
    // În Cubit/BLoC starea este imutabilă. Creăm o listă nouă.
    final currentList = List<Book>.from(state);
    
    if (currentList.any((b) => b.id == book.id)) {
      currentList.removeWhere((b) => b.id == book.id);
    } else {
      currentList.add(book);
    }
    
    emit(currentList); // Notificăm UI-ul cu noua listă
  }
}

// ======================================================================
// 3. BLOC - Încărcarea Cărților (Event Driven - Vezi 8.2.2)
// BLoC-ul primește EVENIMENTE și emite STĂRI
// ======================================================================

// 3.1 Evenimente (Events)
abstract class LibraryEvent {}

class LoadLibraryEvent extends LibraryEvent {} // UI cere încărcarea
class RefreshLibraryEvent extends LibraryEvent {} // UI cere refresh

// 3.2 Stări (States) - Vezi 8.2.2 & 8.4
abstract class LibraryState {}

class LibraryInitial extends LibraryState {}
class LibraryLoading extends LibraryState {}
class LibraryLoaded extends LibraryState {
  final List<Book> books;
  LibraryLoaded(this.books);
}
class LibraryError extends LibraryState {
  final String message;
  LibraryError(this.message);
}

// 3.3 Logică (BLoC Implementation)
class LibraryBloc extends Bloc<LibraryEvent, LibraryState> {
  final BookRepository repository;

  LibraryBloc({required this.repository}) : super(LibraryInitial()) {
    
    // Înregistrarea handler-elor pentru evenimente (on<Event>)
    on<LoadLibraryEvent>(_onLoadLibrary);
    on<RefreshLibraryEvent>(_onLoadLibrary);
  }

  Future<void> _onLoadLibrary(LibraryEvent event, Emitter<LibraryState> emit) async {
    emit(LibraryLoading()); // 1. Emitem starea de încărcare
    try {
      final books = await repository.fetchBooks();
      emit(LibraryLoaded(books)); // 2. Emitem datele primite
    } catch (e) {
      emit(LibraryError("Nu am putut încărca biblioteca: $e")); // 3. Gestionăm eroarea
    }
  }
}

// ======================================================================
// 4. UI - Integrarea în Flutter (Vezi 8.3)
// ======================================================================

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    // MultiBlocProvider injectează instanțele în arborele de widget-uri (Dependency Injection)
    return MultiBlocProvider(
      providers: [
        // Injectăm Repository-ul (dacă am folosi RepositoryProvider) sau direct BLoC-ul
        BlocProvider(
          create: (context) => LibraryBloc(repository: BookRepository())..add(LoadLibraryEvent()),
        ),
        BlocProvider(
          create: (context) => FavoritesCubit(),
        ),
      ],
      child: MaterialApp(
        title: 'Library BLoC & Cubit',
        theme: ThemeData(
          primarySwatch: Colors.indigo,
          useMaterial3: true,
        ),
        home: const HomeScreen(),
      ),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;
  final List<Widget> _pages = const [
    LibraryPage(),
    FavoritesPage(),
  ];

  @override
  Widget build(BuildContext context) {
    // Accesăm starea Cubit-ului pentru a afișa un badge pe tab-ul de favorite
    // context.watch ascultă schimbările (similar cu BlocBuilder)
    final favoritesCount = context.watch<FavoritesCubit>().state.length;

    return Scaffold(
      appBar: AppBar(title: const Text('Book Manager (Cap. 8)')),
      body: _pages[_currentIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) => setState(() => _currentIndex = index),
        items: [
          const BottomNavigationBarItem(
            icon: Icon(Icons.library_books),
            label: 'Bibliotecă (BLoC)',
          ),
          BottomNavigationBarItem(
            icon: Badge(
              label: Text('$favoritesCount'),
              isLabelVisible: favoritesCount > 0,
              child: const Icon(Icons.favorite),
            ),
            label: 'Favorite (Cubit)',
          ),
        ],
      ),
    );
  }
}

// ----------------------------------------------------------------------
// Pagina 1: Bibliotecă (Folosește BLoC pentru Async Data)
// ----------------------------------------------------------------------
class LibraryPage extends StatelessWidget {
  const LibraryPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // BlocBuilder reconstruiește UI-ul în funcție de starea curentă (Vezi 8.3.2)
        Expanded(
          child: BlocBuilder<LibraryBloc, LibraryState>(
            builder: (context, state) {
              if (state is LibraryLoading) {
                return const Center(child: CircularProgressIndicator());
              } else if (state is LibraryError) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.error, color: Colors.red, size: 40),
                      Text(state.message),
                      ElevatedButton(
                        // Trimiterea unui Eveniment către BLoC
                        onPressed: () => context.read<LibraryBloc>().add(LoadLibraryEvent()),
                        child: const Text("Reîncearcă"),
                      )
                    ],
                  ),
                );
              } else if (state is LibraryLoaded) {
                return ListView.builder(
                  itemCount: state.books.length,
                  itemBuilder: (context, index) {
                    final book = state.books[index];
                    return BookItem(book: book);
                  },
                );
              }
              return const Center(child: Text("Stare necunoscută"));
            },
          ),
        ),
      ],
    );
  }
}

// ----------------------------------------------------------------------
// Pagina 2: Favorite (Folosește Cubit pentru Sync State)
// ----------------------------------------------------------------------
class FavoritesPage extends StatelessWidget {
  const FavoritesPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<FavoritesCubit, List<Book>>(
      builder: (context, favoriteBooks) {
        if (favoriteBooks.isEmpty) {
          return const Center(child: Text("Nu ai nicio carte favorită."));
        }
        return ListView.builder(
          itemCount: favoriteBooks.length,
          itemBuilder: (context, index) {
            final book = favoriteBooks[index];
            return Card(
              color: Colors.pink.shade50,
              child: ListTile(
                title: Text(book.title),
                subtitle: Text(book.author),
                trailing: IconButton(
                  icon: const Icon(Icons.delete, color: Colors.red),
                  // Apelăm funcția Cubit-ului direct
                  onPressed: () => context.read<FavoritesCubit>().toggleFavorite(book),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

// ----------------------------------------------------------------------
// Componentă Reutilizabilă
// ----------------------------------------------------------------------
class BookItem extends StatelessWidget {
  final Book book;
  const BookItem({super.key, required this.book});

  @override
  Widget build(BuildContext context) {
    // Putem asculta starea Cubit-ului și în sub-componente
    final isFavorite = context.select<FavoritesCubit, bool>(
      (cubit) => cubit.state.any((b) => b.id == book.id)
    );

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      child: ListTile(
        leading: Icon(Icons.book, color: Colors.indigo.shade300),
        title: Text(book.title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(book.author),
        trailing: IconButton(
          icon: Icon(
            isFavorite ? Icons.favorite : Icons.favorite_border,
            color: isFavorite ? Colors.red : null,
          ),
          onPressed: () {
            // Interacțiune simplă cu Cubit
            context.read<FavoritesCubit>().toggleFavorite(book);
            
            // Feedback vizual (SnackBar) - Optional
            ScaffoldMessenger.of(context).hideCurrentSnackBar();
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(isFavorite ? 'Eliminat din favorite' : 'Adăugat la favorite'),
                duration: const Duration(milliseconds: 500),
              ),
            );
          },
        ),
      ),
    );
  }
}