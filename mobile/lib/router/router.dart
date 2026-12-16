import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/forgot_password_screen.dart';
import '../features/auth/login_screen.dart';
import '../features/auth/signup_screen.dart';
import '../features/auth/verify_email_screen.dart';
import '../features/chat/chat_screen.dart';
import '../features/chat/chats_screen.dart';
import '../features/favorites/favorites_screen.dart';
import '../features/favorites/saved_searches_screen.dart';
import '../features/landlord/landlord_dashboard_screen.dart';
import '../features/landlord/listing_form_screen.dart';
import '../features/landlord/verification_screen.dart';
import '../features/listings/listing_detail_screen.dart';
import '../features/notifications/notifications_screen.dart';
import '../features/profile/profile_screen.dart';
import '../features/reviews/write_review_screen.dart';
import '../features/search/search_screen.dart';
import '../features/visits/request_visit_screen.dart';
import '../features/visits/visits_screen.dart';
import '../providers/session.dart';
import 'app_shell.dart';

final _rootKey = GlobalKey<NavigatorState>();

final router = GoRouter(
  navigatorKey: _rootKey,
  initialLocation: '/explore',
  refreshListenable: session,
  redirect: (context, state) {
    final location = state.uri.path;
    final public = location == '/login' || location == '/signup' || location == '/forgot-password';
    if (session.loading) return null;
    if (!session.signedIn) {
      if (public || location == '/verify-email') return null;
      return '/login';
    }
    if (public) return session.homePath;
    final profile = session.profile;
    if (profile == null) return null;
    if (profile.isLandlord && (location == '/explore' || location == '/favorites' || location == '/saved-searches')) {
      return '/landlord';
    }
    if (!profile.isLandlord && location.startsWith('/landlord')) return '/explore';
    return null;
  },
  routes: [
    GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
    GoRoute(path: '/signup', builder: (context, state) => const SignupScreen()),
    GoRoute(path: '/forgot-password', builder: (context, state) => const ForgotPasswordScreen()),
    GoRoute(path: '/verify-email', builder: (context, state) => const VerifyEmailScreen()),
    ShellRoute(
      builder: (context, state, child) => AppShell(child: child),
      routes: [
        GoRoute(path: '/explore', builder: (context, state) => const SearchScreen()),
        GoRoute(path: '/favorites', builder: (context, state) => const FavoritesScreen()),
        GoRoute(path: '/chats', builder: (context, state) => const ChatsScreen()),
        GoRoute(path: '/visits', builder: (context, state) => const VisitsScreen()),
        GoRoute(path: '/profile', builder: (context, state) => const ProfileScreen()),
        GoRoute(path: '/landlord', builder: (context, state) => const LandlordDashboardScreen()),
      ],
    ),
    GoRoute(path: '/listings/:id', builder: (context, state) => ListingDetailScreen(listingId: state.pathParameters['id']!)),
    GoRoute(path: '/listings/:id/visit', builder: (context, state) => RequestVisitScreen(listingId: state.pathParameters['id']!)),
    GoRoute(path: '/listings/:id/review', builder: (context, state) => WriteReviewScreen(listingId: state.pathParameters['id']!)),
    GoRoute(path: '/chats/:id', builder: (context, state) => ChatScreen(chatId: state.pathParameters['id']!)),
    GoRoute(path: '/saved-searches', builder: (context, state) => const SavedSearchesScreen()),
    GoRoute(path: '/notifications', builder: (context, state) => const NotificationsScreen()),
    GoRoute(path: '/landlord/verification', builder: (context, state) => const VerificationScreen()),
    GoRoute(path: '/landlord/listings/new', builder: (context, state) => const ListingFormScreen()),
    GoRoute(path: '/landlord/listings/:id/edit', builder: (context, state) => ListingFormScreen(listingId: state.pathParameters['id'])),
  ],
);
