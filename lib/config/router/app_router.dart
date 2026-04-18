import 'package:flutter/material.dart';
import '../../features/prestamos/presentation/screens/splash_screen.dart';
import '../../features/auth/presentation/screens/login_screen.dart';
import '../../features/prestamos/presentation/screens/home_screen.dart';
import '../../features/prestamos/presentation/screens/add_loan_screen.dart';
import '../../features/prestamos/presentation/screens/search_screen.dart';
import '../../features/activos/presentation/screens/activos_screen.dart';
import '../../features/sedes/presentation/screens/sedes_screen.dart';

class AppRouter {
  static const splash = '/';
  static const login = '/login';
  static const home = '/home';
  static const addLoan = '/add-loan';
  static const search = '/search';
  static const activos = '/activos';
  static const sedes = '/sedes';

  static Route<dynamic> onGenerateRoute(RouteSettings settings) {
    switch (settings.name) {
      case splash:
        return MaterialPageRoute(builder: (_) => const SplashScreen());
      case login:
        return MaterialPageRoute(builder: (_) => const LoginScreen());
      case home:
        return MaterialPageRoute(builder: (_) => const HomeScreen());
      case addLoan:
        return MaterialPageRoute(builder: (_) => const AddLoanScreen());
      case search:
        return MaterialPageRoute(builder: (_) => const SearchScreen());
      case activos:
        return MaterialPageRoute(builder: (_) => const ActivosScreen());
      case sedes:
        return MaterialPageRoute(builder: (_) => const SedesScreen());
      default:
        return MaterialPageRoute(builder: (_) => const HomeScreen());
    }
  }
}
