// Automatic FlutterFlow imports
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/custom_code/widgets/index.dart'; // Imports other custom widgets
import 'package:flutter/material.dart' hide RepeatMode;
// Begin custom widget code
// DO NOT REMOVE OR MODIFY THE CODE ABOVE!

import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AirbusDictionaryApp extends StatefulWidget {
  const AirbusDictionaryApp({
    super.key,
    this.width,
    this.height,
    this.image1Url,
    this.image2Url,
    this.onTermsClick,
    this.onPrivacyClick,
    this.onContactUsTap,
  });

  final double? width;
  final double? height;
  final String? image1Url;
  final String? image2Url;
  final Future Function()? onTermsClick;
  final Future Function()? onPrivacyClick;
  final Future Function()? onContactUsTap;

  @override
  State<AirbusDictionaryApp> createState() => _AirbusDictionaryAppState();
}

class _FcomEntry {
  const _FcomEntry(this.abbr, this.term);

  final String abbr;
  final String term;
}

class _AirbusDictionaryAppState extends State<AirbusDictionaryApp> {
  // RevenueCat Config (Airbus Dictionary)
  static const String _kAppleApiKey = 'appl_vRdzwUqnbvcphDMaEinQwJjRpSE';
  static const String _kProEntitlementId = 'airbus_dictionary_pro';
  static const String _kDefaultLifetimePackageId = '\u0024rc_lifetime';
  static const String _kDirectProductId = 'com.airbusdictionary.pro.lifetime';

  // Design Palette
  static const Color _kCyan = Color(0xFF38BDF8);
  static const Color _kBgDark = Color(0xFF12141D);
  static const Color _kSurfaceBar = Color(0xFF1A1D29);
  static const Color _kSurfaceCard = Color(0xFF1F2332);
  static const Color _kBorderSlate = Color(0xFF2D3748);
  static const Color _kTextPrimary = Color(0xFFF1F5F9);
  static const Color _kTextSecondary = Color(0xFF94A3B8);
  static const Color _kSuccessTeal = Color(0xFF4DB6AC);

  // Routes
  static const int _routeHome = 0;
  static const int _routeDictionary = 1;
  static const int _routeSaved = 2;
  static const int _routePaywall = 3;

  static const List<String> _alphabet = [
    'ALL',
    'A',
    'B',
    'C',
    'D',
    'E',
    'F',
    'G',
    'H',
    'I',
    'L',
    'M',
    'N',
    'O',
    'P',
    'Q',
    'R',
    'S',
    'T',
    'U',
    'V',
    'W',
    'X',
    'Z',
  ];

  // Dictionary State
  final TextEditingController _searchController = TextEditingController();
  List<_FcomEntry> _filteredData = [];
  List<String> _savedAbbreviations = [];
  String _selectedLetter = 'ALL';

  // Navigation State
  int _currentRoute = _routeHome;
  int? _pendingTargetRoute;

  // RevenueCat State
  bool _isPro = false;
  bool _sessionPurchaseConfirmed = false;
  bool _listenerAttached = false;
  bool _isLoadingOfferings = false;
  bool _isPurchasing = false;
  bool _isRestoring = false;
  Package? _lifetimePackage;
  StoreProduct? _directProduct;
  String? _livePriceString;
  String? _lastLoadError;

  // Status Banner State
  String? _toastMessage;
  Color _toastAccent = const Color(0xFFFFFFFF);
  IconData _toastIcon = Icons.info_outline_rounded;
  Timer? _toastTimer;

  @override
  void initState() {
    super.initState();
    _filteredData = List<_FcomEntry>.of(_AirbusFcomData.items);
    _searchController.addListener(_applyFilters);
    _loadSavedItems();
    _initRevenueCatCheck();
  }

  @override
  void dispose() {
    _toastTimer?.cancel();
    _searchController.removeListener(_applyFilters);
    _searchController.dispose();
    if (_listenerAttached && !kIsWeb) {
      try {
        Purchases.removeCustomerInfoUpdateListener(_onCustomerInfoUpdated);
      } catch (_) {}
      _listenerAttached = false;
    }
    super.dispose();
  }

  // ===========================================================================
  // DICTIONARY SEARCH & BOOKMARKS
  // ===========================================================================
  void _applyFilters() {
    final String query = _searchController.text.toLowerCase().trim();
    if (!mounted) return;
    setState(() {
      _filteredData = _AirbusFcomData.items.where((_FcomEntry item) {
        final bool matchesQuery = item.abbr.toLowerCase().contains(query) ||
            item.term.toLowerCase().contains(query);
        final bool matchesLetter = _selectedLetter == 'ALL' ||
            item.abbr.toUpperCase().startsWith(_selectedLetter);
        return matchesQuery && matchesLetter;
      }).toList();
    });
  }

  Future<void> _loadSavedItems() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _savedAbbreviations = prefs.getStringList('saved_abbrs') ?? [];
    });
  }

  Future<void> _toggleSave(String abbr) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final List<String> updated = List<String>.from(_savedAbbreviations);
    final bool wasSaved = updated.contains(abbr);
    if (wasSaved) {
      updated.remove(abbr);
    } else {
      updated.add(abbr);
    }
    setState(() {
      _savedAbbreviations = updated;
    });
    await prefs.setStringList('saved_abbrs', updated);
    _showToast(
      wasSaved ? 'Removed from saved' : 'Saved successfully!',
      isSuccess: !wasSaved,
      isError: wasSaved,
    );
  }

  // ===========================================================================
  // REVENUECAT SYNC & BULLETPROOF UNLOCK
  // ===========================================================================
  bool _hasProAccess(CustomerInfo info) {
    if (info.entitlements.active.containsKey(_kProEntitlementId)) {
      return true;
    }
    if (info.entitlements.active.isNotEmpty) {
      return true;
    }
    final String? loadedProductId =
        _lifetimePackage?.storeProduct.identifier ?? _directProduct?.identifier;
    if (info.allPurchasedProductIdentifiers.contains(_kDirectProductId) ||
        (loadedProductId != null &&
            info.allPurchasedProductIdentifiers.contains(loadedProductId))) {
      return true;
    }
    for (final StoreTransaction tx in info.nonSubscriptionTransactions) {
      if (tx.productIdentifier == _kDirectProductId ||
          (loadedProductId != null &&
              tx.productIdentifier == loadedProductId)) {
        return true;
      }
    }
    return false;
  }

  CustomerInfo? _extractCustomerInfo(dynamic result) {
    if (result is CustomerInfo) {
      return result;
    }
    try {
      final dynamic info = result.customerInfo;
      if (info is CustomerInfo) {
        return info;
      }
    } catch (_) {}
    return null;
  }

  void _onCustomerInfoUpdated(CustomerInfo info) {
    final bool hasPro = _hasProAccess(info);
    if (!mounted) return;
    if (hasPro || !_sessionPurchaseConfirmed) {
      if (_isPro != hasPro) {
        setState(() => _isPro = hasPro);
      }
    }
  }

  void _unlockProAccess({required String message}) {
    _sessionPurchaseConfirmed = true;
    if (!mounted) return;
    HapticFeedback.heavyImpact();
    final int destination = _currentRoute == _routePaywall
        ? (_pendingTargetRoute ?? _routeHome)
        : _currentRoute;
    setState(() {
      _isPro = true;
      _pendingTargetRoute = null;
      _currentRoute = destination;
    });
    _showToast(message, isSuccess: true);
  }

  Future<bool> _ensureConfigured() async {
    if (kIsWeb) return false;
    try {
      final bool configured = await Purchases.isConfigured;
      if (!configured) {
        await Purchases.configure(PurchasesConfiguration(_kAppleApiKey));
      }
      if (!_listenerAttached) {
        Purchases.addCustomerInfoUpdateListener(_onCustomerInfoUpdated);
        _listenerAttached = true;
      }
      return true;
    } catch (e) {
      _lastLoadError = 'Config error: $e';
      return false;
    }
  }

  Future<void> _initRevenueCatCheck() async {
    if (kIsWeb) return;
    if (!await _ensureConfigured()) return;
    await Future.wait([
      _refreshEntitlementStatus(forceFresh: true),
      _loadLifetimeOffering(),
    ]);
  }

  Future<bool> _refreshEntitlementStatus({bool forceFresh = false}) async {
    if (!await _ensureConfigured()) return _isPro;
    try {
      if (forceFresh) {
        try {
          await Purchases.invalidateCustomerInfoCache();
        } catch (_) {}
      }
      final CustomerInfo info = await Purchases.getCustomerInfo();
      final bool hasPro = _hasProAccess(info);
      if (mounted && (hasPro || !_sessionPurchaseConfirmed)) {
        setState(() => _isPro = hasPro);
      }
      return hasPro || _sessionPurchaseConfirmed;
    } catch (_) {
      return _isPro;
    }
  }

  Future<void> _loadLifetimeOffering() async {
    if (!await _ensureConfigured()) return;
    if (mounted) {
      setState(() {
        _isLoadingOfferings = true;
        _lastLoadError = null;
      });
    }
    try {
      final Offerings offerings = await Purchases.getOfferings();
      final Offering? targetOffering = offerings.current ??
          offerings.getOffering('default') ??
          (offerings.all.values.isNotEmpty ? offerings.all.values.first : null);

      if (targetOffering != null) {
        final Package? pkg = targetOffering.lifetime ??
            targetOffering.getPackage(_kDefaultLifetimePackageId) ??
            (targetOffering.availablePackages.isNotEmpty
                ? targetOffering.availablePackages.first
                : null);

        if (pkg != null && mounted) {
          setState(() {
            _lifetimePackage = pkg;
            _livePriceString = pkg.storeProduct.priceString;
            _lastLoadError = null;
          });
          return;
        }
      }

      final List<StoreProduct> directProducts = await Purchases.getProducts(
        [_kDirectProductId],
        productCategory: ProductCategory.nonSubscription,
      );

      if (directProducts.isNotEmpty && mounted) {
        setState(() {
          _directProduct = directProducts.first;
          _livePriceString = directProducts.first.priceString;
          _lastLoadError = null;
        });
        return;
      }

      _lastLoadError = 'Apple returned 0 products for $_kDirectProductId';
    } on PlatformException catch (e) {
      final String detail = e.message ?? e.details?.toString() ?? 'Load error';
      _lastLoadError = 'RC [${e.code}]: $detail';
    } catch (e) {
      _lastLoadError = 'Load error: $e';
    } finally {
      if (mounted) {
        setState(() => _isLoadingOfferings = false);
      }
    }
  }

  Future<void> _handlePurchaseLifetime() async {
    if (_isPurchasing || _isRestoring) return;
    if (kIsWeb) {
      _showToast('Purchases are available on iOS devices.');
      return;
    }

    HapticFeedback.mediumImpact();
    setState(() => _isPurchasing = true);

    try {
      if (_lifetimePackage == null && _directProduct == null) {
        await _loadLifetimeOffering();
      }
      final Package? pkg = _lifetimePackage;
      final StoreProduct? direct = _directProduct;

      if (pkg == null && direct == null) {
        if (mounted) {
          _showToast(
            _lastLoadError ??
                'Unable to load product right now. Please try again.',
            isError: true,
          );
        }
        return;
      }

      final dynamic purchaseResult = (pkg != null)
          ? await Purchases.purchasePackage(pkg)
          : await Purchases.purchaseStoreProduct(direct!);

      final CustomerInfo? directInfo = _extractCustomerInfo(purchaseResult);
      bool hasPro = directInfo != null && _hasProAccess(directInfo);
      if (!hasPro) {
        hasPro = await _refreshEntitlementStatus(forceFresh: true);
      }

      _unlockProAccess(message: 'Lifetime Pro unlocked. Welcome aboard.');
    } on PlatformException catch (e) {
      final PurchasesErrorCode code = PurchasesErrorHelper.getErrorCode(e);
      if (code == PurchasesErrorCode.productAlreadyPurchasedError) {
        try {
          await Purchases.invalidateCustomerInfoCache();
        } catch (_) {}
        try {
          final CustomerInfo restoredInfo = await Purchases.restorePurchases();
          if (_hasProAccess(restoredInfo)) {
            _unlockProAccess(
              message: 'Purchase restored. Full access unlocked.',
            );
            return;
          }
        } catch (_) {}
      }
      if (code != PurchasesErrorCode.purchaseCancelledError && mounted) {
        final String errMsg = e.message ?? 'Please try again.';
        _showToast('Purchase error [${e.code}]: $errMsg', isError: true);
      }
    } catch (e) {
      if (mounted) {
        _showToast('Error: $e', isError: true);
      }
    } finally {
      if (mounted) {
        setState(() => _isPurchasing = false);
      }
    }
  }

  Future<void> _handleRestorePurchases() async {
    if (_isRestoring || _isPurchasing) return;
    if (kIsWeb) {
      _showToast('Restore is available on iOS devices.');
      return;
    }

    HapticFeedback.lightImpact();
    setState(() => _isRestoring = true);

    try {
      if (!await _ensureConfigured()) return;
      try {
        await Purchases.invalidateCustomerInfoCache();
      } catch (_) {}

      final CustomerInfo info = await Purchases.restorePurchases();
      final bool hasPro = _hasProAccess(info);
      if (!mounted) return;

      if (hasPro) {
        _unlockProAccess(message: 'Purchase restored. Full access unlocked.');
      } else {
        _showToast('No previous purchase found for this account.');
      }
    } catch (_) {
      if (mounted) {
        _showToast(
          'Restore failed. Check your connection and try again.',
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isRestoring = false);
      }
    }
  }

  void _showToast(
    String message, {
    bool isSuccess = false,
    bool isError = false,
  }) {
    _toastTimer?.cancel();
    if (!mounted) return;
    setState(() {
      _toastMessage = message;
      _toastAccent = isSuccess
          ? _kSuccessTeal
          : isError
              ? const Color(0xFFFF5252)
              : _kTextPrimary;
      _toastIcon = isSuccess
          ? Icons.check_circle_outline_rounded
          : isError
              ? Icons.error_outline_rounded
              : Icons.info_outline_rounded;
    });
    _toastTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) {
        setState(() => _toastMessage = null);
      }
    });
  }

  // ===========================================================================
  // NAVIGATION & ACCESS GATING
  // ===========================================================================
  void _navigateTo(int route) {
    if (_currentRoute == route) return;
    setState(() => _currentRoute = route);
  }

  void _openPaywall({int? targetRoute}) {
    if (targetRoute != null) {
      _pendingTargetRoute = targetRoute;
    }
    if (_livePriceString == null && !_isLoadingOfferings && !kIsWeb) {
      _loadLifetimeOffering();
    }
    setState(() => _currentRoute = _routePaywall);
  }

  Future<void> _handleProtectedCardTap(int targetRoute) async {
    if (_isPro) {
      _navigateTo(targetRoute);
      return;
    }
    if (_livePriceString == null && !_isLoadingOfferings && !kIsWeb) {
      _loadLifetimeOffering();
    }
    HapticFeedback.lightImpact();
    _pendingTargetRoute = targetRoute;
    await _showUnlockPromptDialog(targetRoute);
  }

  Future<void> _showUnlockPromptDialog(int targetRoute) async {
    final bool isDictionary = targetRoute == _routeDictionary;
    final String title = isDictionary ? 'Airbus Abbreviations' : 'Saved Items';
    final String description = isDictionary
        ? 'Unlock the complete Airbus FCOM dictionary with instant search, A-Z filtering, and offline access.'
        : 'Unlock bookmarks to save, organize, and quickly review your most important Airbus abbreviations.';

    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Unlock Pro',
      barrierColor: const Color(0xB805070C),
      transitionDuration: const Duration(milliseconds: 210),
      pageBuilder: (dialogContext, anim1, anim2) {
        return BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 360),
                child: Material(
                  color: Colors.transparent,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(24, 26, 24, 18),
                    decoration: BoxDecoration(
                      color: _kSurfaceCard,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: _kBorderSlate),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x99000000),
                          blurRadius: 32,
                          offset: Offset(0, 14),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: _kSurfaceBar,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: _kBorderSlate),
                            ),
                            child: const Icon(
                              Icons.lock_outline_rounded,
                              color: _kTextPrimary,
                              size: 22,
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        Text(
                          title,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: _kTextPrimary,
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.3,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          description,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: _kTextSecondary,
                            fontSize: 13.5,
                            height: 1.45,
                          ),
                        ),
                        const SizedBox(height: 22),
                        SizedBox(
                          height: 48,
                          child: ElevatedButton(
                            onPressed: () {
                              Navigator.of(dialogContext).pop();
                              _openPaywall(targetRoute: targetRoute);
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: _kBgDark,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(13),
                              ),
                            ),
                            child: const Text(
                              'Unlock Now',
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: () => Navigator.of(dialogContext).pop(),
                          style: TextButton.styleFrom(
                            foregroundColor: _kTextSecondary,
                            padding: const EdgeInsets.symmetric(vertical: 8),
                          ),
                          child: const Text(
                            'Not Now',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
      transitionBuilder: (ctx, anim, secondaryAnim, child) {
        final CurvedAnimation curved = CurvedAnimation(
          parent: anim,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.94, end: 1.0).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  // ===========================================================================
  // ROOT BUILD
  // ===========================================================================
  @override
  Widget build(BuildContext context) {
    return Container(
      width: widget.width ?? double.infinity,
      height: widget.height ?? double.infinity,
      color: _kBgDark,
      child: Stack(
        children: [
          Positioned.fill(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              child: _buildCurrentRoute(),
            ),
          ),
          if (_toastMessage != null)
            Positioned(
              left: 20,
              right: 20,
              top: MediaQuery.of(context).padding.top + 12,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Material(
                    color: Colors.transparent,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        color: _kSurfaceCard.withAlpha(245),
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(
                          color: _toastAccent.withAlpha(105),
                        ),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x66000000),
                            blurRadius: 18,
                            offset: Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(_toastIcon, color: _toastAccent, size: 18),
                          const SizedBox(width: 10),
                          Flexible(
                            child: Text(
                              _toastMessage!,
                              style: const TextStyle(
                                color: _kTextPrimary,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCurrentRoute() {
    if (_currentRoute == _routeDictionary) {
      return KeyedSubtree(
        key: const ValueKey('route_dictionary'),
        child: _buildDictionaryScreen(),
      );
    }
    if (_currentRoute == _routeSaved) {
      return KeyedSubtree(
        key: const ValueKey('route_saved'),
        child: _buildSavedScreen(),
      );
    }
    if (_currentRoute == _routePaywall) {
      return KeyedSubtree(
        key: const ValueKey('route_paywall'),
        child: _buildPaywallScreen(),
      );
    }
    return KeyedSubtree(
      key: const ValueKey('route_home'),
      child: _buildHomeScreen(),
    );
  }

  // ===========================================================================
  // 1. HOME SCREEN
  // ===========================================================================
  Widget _buildHomeScreen() {
    return Scaffold(
      backgroundColor: _kBgDark,
      appBar: AppBar(
        elevation: 0,
        automaticallyImplyLeading: false,
        backgroundColor: _kBgDark,
        title: const Text(
          'Airbus Dictionary',
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.2,
            color: _kCyan,
          ),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Column(
            children: [
              Expanded(
                child: _buildMenuCard(
                  title: 'Airbus Abbreviations',
                  subtitle:
                      'Access the complete dictionary of Airbus operational acronyms and terminologies.',
                  imageUrl: widget.image1Url,
                  onTap: () => _handleProtectedCardTap(_routeDictionary),
                ),
              ),
              const SizedBox(height: 20),
              Expanded(
                child: _buildMenuCard(
                  title: 'Saved Items',
                  subtitle:
                      'Review your bookmarked abbreviations and quick references anytime.',
                  imageUrl: widget.image2Url,
                  onTap: () => _handleProtectedCardTap(_routeSaved),
                ),
              ),
              const SizedBox(height: 10),
              Container(
                padding:
                    const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
                child: Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 14,
                  runSpacing: 6,
                  children: [
                    if (!_isPro)
                      GestureDetector(
                        onTap: _isRestoring ? null : _handleRestorePurchases,
                        child: Text(
                          _isRestoring ? 'Restoring...' : 'Restore Purchase',
                          style: const TextStyle(
                            color: _kTextSecondary,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                            decoration: TextDecoration.underline,
                            decorationColor: _kTextSecondary,
                          ),
                        ),
                      ),
                    GestureDetector(
                      onTap: () async {
                        await widget.onTermsClick?.call();
                      },
                      child: const Text(
                        'Terms of use',
                        style: TextStyle(
                          color: _kTextSecondary,
                          fontSize: 13.5,
                          decoration: TextDecoration.underline,
                          decorationColor: _kTextSecondary,
                        ),
                      ),
                    ),
                    GestureDetector(
                      onTap: () async {
                        await widget.onPrivacyClick?.call();
                      },
                      child: const Text(
                        'Privacy policy',
                        style: TextStyle(
                          color: _kTextSecondary,
                          fontSize: 13.5,
                          decoration: TextDecoration.underline,
                          decorationColor: _kTextSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMenuCard({
    required String title,
    required String subtitle,
    required String? imageUrl,
    required VoidCallback onTap,
  }) {
    String? finalImageUrl = imageUrl;
    if (finalImageUrl != null &&
        finalImageUrl.contains('github.com') &&
        finalImageUrl.contains('/blob/')) {
      finalImageUrl = finalImageUrl
          .replaceFirst('github.com', 'raw.githubusercontent.com')
          .replaceFirst('/blob/', '/');
    }

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: _kSurfaceCard,
          image: (finalImageUrl != null && finalImageUrl.isNotEmpty)
              ? DecorationImage(
                  image: NetworkImage(finalImageUrl),
                  fit: BoxFit.cover,
                )
              : null,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(128),
              blurRadius: 10,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.black.withAlpha(178),
                Colors.black.withAlpha(51),
                Colors.black.withAlpha(204),
              ],
            ),
          ),
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: _kCyan,
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                subtitle,
                style: const TextStyle(
                  color: Color(0xFFE2E8F0),
                  fontSize: 15,
                  height: 1.4,
                ),
              ),
              const Spacer(),
              const Align(
                alignment: Alignment.bottomRight,
                child: Icon(
                  Icons.arrow_forward_ios,
                  color: _kCyan,
                  size: 24,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // 2. DICTIONARY SCREEN
  // ===========================================================================
  Widget _buildDictionaryScreen() {
    return Scaffold(
      backgroundColor: _kBgDark,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: _kSurfaceBar,
        centerTitle: true,
        title: const Text(
          'Airbus Dictionary',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.2,
            color: _kCyan,
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: _kCyan),
          onPressed: () {
            FocusScope.of(context).unfocus();
            _navigateTo(_routeHome);
          },
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              color: _kSurfaceBar,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: _kSuccessTeal,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'GLOBAL AIRBUS FLEETS',
                        style: TextStyle(
                          color: _kTextSecondary,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 1.0,
                        ),
                      ),
                    ],
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: _kCyan.withAlpha(31),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: _kCyan.withAlpha(77)),
                    ),
                    child: Text(
                      '${_filteredData.length} ITEMS',
                      style: const TextStyle(
                        color: _kCyan,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12.0),
              child: TextField(
                controller: _searchController,
                style: const TextStyle(color: Colors.white, fontSize: 15),
                decoration: InputDecoration(
                  hintText: 'Search Airbus abbreviation or description...',
                  hintStyle:
                      const TextStyle(color: Color(0xFF64748B), fontSize: 13),
                  prefixIcon: const Icon(Icons.search, color: _kCyan),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          icon:
                              const Icon(Icons.clear, color: Color(0xFF64748B)),
                          onPressed: () {
                            _searchController.clear();
                            FocusScope.of(context).unfocus();
                          },
                        )
                      : const SizedBox.shrink(),
                  filled: true,
                  fillColor: const Color(0xFF222736),
                  contentPadding:
                      const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: _kBorderSlate),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: _kCyan, width: 1.5),
                  ),
                ),
              ),
            ),
            SizedBox(
              height: 38,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                itemCount: _alphabet.length,
                itemBuilder: (context, index) {
                  final String letter = _alphabet[index];
                  final bool isSelected = letter == _selectedLetter;
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: ChoiceChip(
                      label: Text(
                        letter,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: isSelected ? _kBgDark : _kTextSecondary,
                        ),
                      ),
                      selected: isSelected,
                      selectedColor: _kCyan,
                      backgroundColor: _kSurfaceBar,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                        side: BorderSide(
                          color: isSelected ? _kCyan : _kBorderSlate,
                        ),
                      ),
                      showCheckmark: false,
                      onSelected: (selected) {
                        FocusScope.of(context).unfocus();
                        setState(() {
                          _selectedLetter = selected ? letter : 'ALL';
                        });
                        _applyFilters();
                      },
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: _filteredData.isEmpty
                  ? const Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.search_off,
                              size: 48, color: Color(0xFF475569)),
                          SizedBox(height: 12),
                          Text(
                            'No matching Airbus terms found',
                            style: TextStyle(
                              color: _kTextSecondary,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                      itemCount: _filteredData.length,
                      itemBuilder: (context, index) {
                        final _FcomEntry item = _filteredData[index];
                        final String abbr = item.abbr;
                        final String term = item.term;
                        final bool isSaved = _savedAbbreviations.contains(abbr);

                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          decoration: BoxDecoration(
                            color: _kSurfaceCard,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: _kBorderSlate),
                          ),
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 4),
                            title: Text(
                              abbr,
                              style: const TextStyle(
                                color: _kCyan,
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                                fontFamily: 'monospace',
                              ),
                            ),
                            subtitle: Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                term,
                                style: const TextStyle(
                                  color: Color(0xFFE2E8F0),
                                  fontSize: 13.5,
                                  height: 1.3,
                                ),
                              ),
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.copy_rounded,
                                      size: 18, color: Color(0xFF64748B)),
                                  onPressed: () {
                                    Clipboard.setData(
                                      ClipboardData(text: '$abbr - $term'),
                                    );
                                    _showToast('Copied: $abbr',
                                        isSuccess: true);
                                  },
                                ),
                                IconButton(
                                  icon: Icon(
                                    isSaved
                                        ? Icons.bookmark
                                        : Icons.bookmark_border,
                                    size: 22,
                                    color: isSaved
                                        ? _kCyan
                                        : const Color(0xFF64748B),
                                  ),
                                  onPressed: () => _toggleSave(abbr),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // 3. SAVED ITEMS SCREEN
  // ===========================================================================
  Widget _buildSavedScreen() {
    final List<_FcomEntry> savedData = _AirbusFcomData.items
        .where((_FcomEntry item) => _savedAbbreviations.contains(item.abbr))
        .toList();

    return Scaffold(
      backgroundColor: _kBgDark,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: _kSurfaceBar,
        centerTitle: true,
        title: const Text(
          'Saved Items',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.2,
            color: _kCyan,
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: _kCyan),
          onPressed: () => _navigateTo(_routeHome),
        ),
      ),
      body: SafeArea(
        child: savedData.isEmpty
            ? const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.bookmark_border,
                        size: 64, color: Color(0xFF475569)),
                    SizedBox(height: 16),
                    Text(
                      'No saved items yet.',
                      style: TextStyle(
                        color: _kTextSecondary,
                        fontSize: 16,
                      ),
                    ),
                  ],
                ),
              )
            : ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: savedData.length,
                itemBuilder: (context, index) {
                  final _FcomEntry item = savedData[index];
                  final String abbr = item.abbr;
                  final String term = item.term;

                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      color: _kSurfaceCard,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: _kBorderSlate),
                    ),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 4),
                      title: Text(
                        abbr,
                        style: const TextStyle(
                          color: _kCyan,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          fontFamily: 'monospace',
                        ),
                      ),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          term,
                          style: const TextStyle(
                            color: Color(0xFFE2E8F0),
                            fontSize: 13.5,
                            height: 1.3,
                          ),
                        ),
                      ),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline,
                            size: 22, color: Colors.redAccent),
                        onPressed: () => _toggleSave(abbr),
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }

  // ===========================================================================
  // 4. CLEAN MINIMALIST PAYWALL SCREEN
  // ===========================================================================
  Widget _buildPaywallScreen() {
    return Scaffold(
      backgroundColor: _kBgDark,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final bool isTablet = constraints.maxWidth >= 650;
            return CustomScrollView(
              physics: const ClampingScrollPhysics(),
              slivers: [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      isTablet ? 36 : 24,
                      12,
                      isTablet ? 36 : 24,
                      20,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 440),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    onTap: () => _navigateTo(_routeHome),
                                    borderRadius: BorderRadius.circular(20),
                                    child: Container(
                                      width: 34,
                                      height: 34,
                                      decoration: BoxDecoration(
                                        color: _kSurfaceCard,
                                        shape: BoxShape.circle,
                                        border:
                                            Border.all(color: _kBorderSlate),
                                      ),
                                      child: const Icon(
                                        Icons.close_rounded,
                                        color: _kTextSecondary,
                                        size: 18,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const Spacer(flex: 2),
                            Center(
                              child: Container(
                                width: 56,
                                height: 56,
                                decoration: BoxDecoration(
                                  color: _kSurfaceCard,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: _kBorderSlate),
                                ),
                                child: const Icon(
                                  Icons.menu_book_rounded,
                                  color: _kCyan,
                                  size: 26,
                                ),
                              ),
                            ),
                            const SizedBox(height: 22),
                            const Text(
                              'Airbus Dictionary Pro',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: _kTextPrimary,
                                fontSize: 27,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.6,
                              ),
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'Pay once. Own it forever.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: _kTextSecondary,
                                fontSize: 15,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 30),
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 6),
                              child: Column(
                                children: [
                                  _buildPaywallFeatureLine(
                                    'Complete Airbus FCOM abbreviations library',
                                  ),
                                  const SizedBox(height: 14),
                                  _buildPaywallFeatureLine(
                                    'Instant keyword search & A-Z quick filter',
                                  ),
                                  const SizedBox(height: 14),
                                  _buildPaywallFeatureLine(
                                    'Bookmark & organize your Saved Items list',
                                  ),
                                  const SizedBox(height: 14),
                                  _buildPaywallFeatureLine(
                                    '100% offline cockpit access & one-tap copy',
                                  ),
                                  const SizedBox(height: 14),
                                  _buildPaywallFeatureLine(
                                    'One-time payment - all future updates free',
                                  ),
                                ],
                              ),
                            ),
                            const Spacer(flex: 3),
                            const SizedBox(height: 26),
                            InkWell(
                              onTap: (_livePriceString == null &&
                                      !_isLoadingOfferings &&
                                      !kIsWeb)
                                  ? _loadLifetimeOffering
                                  : null,
                              borderRadius: BorderRadius.circular(16),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                  vertical: 16,
                                ),
                                decoration: BoxDecoration(
                                  color: _kSurfaceCard,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: _kBorderSlate),
                                ),
                                child: Row(
                                  children: [
                                    const Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Lifetime Access',
                                            style: TextStyle(
                                              color: _kTextPrimary,
                                              fontSize: 15.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          SizedBox(height: 3),
                                          Text(
                                            'One-time purchase • No subscription',
                                            style: TextStyle(
                                              color: _kTextSecondary,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    if (_isLoadingOfferings)
                                      const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          valueColor:
                                              AlwaysStoppedAnimation<Color>(
                                            _kTextSecondary,
                                          ),
                                        ),
                                      )
                                    else if (_livePriceString != null)
                                      Text(
                                        _livePriceString!,
                                        style: const TextStyle(
                                          color: _kTextPrimary,
                                          fontSize: 20,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      )
                                    else
                                      const Text(
                                        'Once',
                                        style: TextStyle(
                                          color: _kTextSecondary,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            SizedBox(
                              height: 54,
                              child: ElevatedButton(
                                onPressed: _isPurchasing
                                    ? null
                                    : _handlePurchaseLifetime,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  disabledBackgroundColor:
                                      const Color(0xCCFFFFFF),
                                  foregroundColor: _kBgDark,
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(15),
                                  ),
                                ),
                                child: _isPurchasing
                                    ? const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.2,
                                          valueColor:
                                              AlwaysStoppedAnimation<Color>(
                                            _kBgDark,
                                          ),
                                        ),
                                      )
                                    : Text(
                                        _livePriceString != null
                                            ? 'Unlock Lifetime • $_livePriceString'
                                            : 'Unlock Lifetime',
                                        style: const TextStyle(
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                              ),
                            ),
                            const SizedBox(height: 18),
                            Wrap(
                              alignment: WrapAlignment.center,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 2,
                              runSpacing: 4,
                              children: [
                                _buildPaywallFooterAction(
                                  label: _isRestoring
                                      ? 'Restoring...'
                                      : 'Restore Purchase',
                                  onTap: _isRestoring
                                      ? () {}
                                      : _handleRestorePurchases,
                                ),
                                _buildPaywallDot(),
                                _buildPaywallFooterAction(
                                  label: 'Privacy Policy',
                                  onTap: () async {
                                    await widget.onPrivacyClick?.call();
                                  },
                                ),
                                _buildPaywallDot(),
                                _buildPaywallFooterAction(
                                  label: 'Terms of Use',
                                  onTap: () async {
                                    await widget.onTermsClick?.call();
                                  },
                                ),
                                _buildPaywallDot(),
                                _buildPaywallFooterAction(
                                  label: 'Contact Us',
                                  onTap: () async {
                                    await widget.onContactUsTap?.call();
                                  },
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildPaywallFeatureLine(String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(
            color: _kSurfaceCard,
            shape: BoxShape.circle,
            border: Border.all(color: _kBorderSlate),
          ),
          child: const Icon(
            Icons.check_rounded,
            color: _kCyan,
            size: 13,
          ),
        ),
        const SizedBox(width: 13),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              color: _kTextPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w500,
              height: 1.3,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPaywallFooterAction({
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Text(
          label,
          style: const TextStyle(
            color: _kTextSecondary,
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _buildPaywallDot() {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 2),
      child: Text(
        '•',
        style: TextStyle(
          color: _kBorderSlate,
          fontSize: 13,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

// =============================================================================
// COMPLETE AIRBUS FCOM DATASET (UNABRIDGED)
// =============================================================================
class _AirbusFcomData {
  static final List<_FcomEntry> items =
      _blob.split(';').where((String s) => s.contains('|')).map((String e) {
    final int idx = e.indexOf('|');
    return _FcomEntry(
      e.substring(0, idx),
      e.substring(idx + 1),
    );
  }).toList(growable: false);

  static const String _blob =
      'A\u003EB|A is greater than B;A≥B|A is greater than or equal to B;A\u003CB|A is less than B;'
      'A≤B|A is less than or equal to B;A/BRK|Autobrake;A/C|Aircraft;A/P|Autopilot;AP|Autopilot;'
      'A/S|Airspeed;A/SKID|Anti-skid;A/THR|Auto Thrust;AA|Airworthiness Authorities;AB|Abort;'
      'ABCU|Alternate Braking Control Unit;ABN|Abnormal;ABV|Above;AC|Alternating Current;'
      'ACARS|ARINC Communication Addressing and Reporting System;ACAS|Airborne Collision Avoidance System;'
      'ACCEL|Acceleration;ACC|Active Clearance Control;ACCU|Accumulator;ACP|Audio Control Panel;'
      'ACSC|Air Conditioning System Controller;ACT|Additional Center Tank;ADF|Automatic Direction Finder;'
      'ADIRS|Air Data Inertial Reference System;ADIRU|Air Data Inertial Reference Unit;'
      'ADM|Air Data Module;ADR|Air Data Reference;ADS-B|Automatic Dependent Surveillance-Broadcast;'
      'ADV|Advisory;AEVC|Avionic Equipment Ventilation Controller;AFM|Airplane Flight Manual;'
      'AFS|Auto Flight System;AGL|Above Ground Level;AIDS|Aircraft Integrated Data System;'
      'AIL|Aileron;AIME|Autonomous Integrity Monitoring Extrapolation;AIU|Audio Interface Unit;'
      'ALT|Altitude;ALTN|Alternate;AMI|Airline Modifiable Information;AMU|Audio Management Unit;'
      'ANT|Antenna;AOA|Angle of Attack;AOC|Airline Operational Control;APP|Approach;APPR|Approach;'
      'APPU|Asymmetry Position Pick-off Unit;APU|Auxiliary Power Unit;AR|Authorization Required;'
      'ARINC|Aeronautical Radio Incorporated;ARN|Aircraft Registration Number;'
      'ARP|Aerospace Recommended Practice;ARPT|Airport;ASAP|As Soon As Possible;'
      'ASI|Air Speed Indicator;ASP|Audio Selector Panel;ATC|Air Traffic Control;'
      'ATM|Air Traffic Management;ATN|Aeronautical Telecommunications Network;'
      'ATE|Automatic Test Equipment;ATIS|Airbus Technical Information System;ATS|Auto Thrust System;'
      'ATSAW|Airborne Traffic Situational Awareness;ATSU|Air Traffic Service Unit;ATT|Attitude;'
      'AUTO|Automatic;AVNCS|Avionics;AWY|Airway;B/C|Back Course;BARO|Barometric;BAT|Battery;'
      'BCL|Battery Charge Limiter;BCDS|Bite Centralized Data System;BCU|Backup Control Unit;'
      'BDDV|Brake Dual Distribution Valve;BITE|Built-In Test Equipment;BIU|BITE Interface Unit;'
      'BFE|Buyer Furnished Equipment;BFO|Beat Frequency Oscillator;BMC|Bleed Monitoring Computer;'
      'BNR|Binary;BRG|Bearing;BRK|Brake;BRT|Bright;BSCU|Braking Steering Control Unit;'
      'BTC|Bus Tie Contactor;BTL|Bottle;BUS|Busbar;C/B|Circuit Breaker;CB|Circuit Breaker;'
      'C/L|Checklist;CL|Checklist;CAB|Cabin;CAPT|Captain, Capture;CAS|Calibrated Airspeed;'
      'CAT|Category;CBMS|Circuit Breaker Monitoring System;CCD|Cursor Control Device;'
      'CDL|Configuration Deviation List;CDLS|Cockpit Door Locking System;'
      'CDSS|Cockpit Door Surveillance System;CDU|Control Display Unit;CF|Cost of Fuel;'
      'CFDIU|Centralized Fault Display Interface Unit;CFDS|Centralized Fault Display System;'
      'CG|Center of Gravity;CHAN|Channel;CHG|Change;CHK|Check;CI|Cost Index;'
      'CIDS|Cabin Intercommunication Data System;CKPT|Cockpit;CLB|Climb;CLR|Clear;CLSD|Closed;'
      'CM1(2)|Crewmember 1 (left seat) or 2 (right seat);CM1|Crewmember 1 (left seat);'
      'CM2|Crewmember 2 (right seat);CMPTR|Computer;'
      'CMS|Constant Mach Segment / Centralized Maintenance System;CNSU|Cabin Network Server Unit;'
      'CO|Company;CO RTE|Company Route;COND|Conditioning;CONF|Configuration;CONT|Continuous;'
      'CPC|Cabin Pressure Controller;CPCU|Cabin Pressure Controller Unit;'
      'CPDLC|Controller-Pilot Data Link Communication;CRC|Continuous Repetitive Chime;CRG|Cargo;'
      'CRS|Course;CRT|Cathode Ray Tube;CRZ|Cruise;CSAS|Conditioned Service Air System;'
      'CSCU|Cargo Smoke Control Unit;CSD|Constant Speed Drive;CSMG|Constant Speed Motor/Generator;'
      'CSTR|Constraint;CT|Cost of Time;CTL|Control;CTL PNL|Control Panel;CTR|Center;'
      'CVR|Cockpit Voice Recorder;DA|Drift Angle;DAC|Digital to Analog Converter;'
      'DAR|Digital AIDS Recorder;DC|Direct Current;DCDU|Datalink Control and Display Unit;'
      'DCL|Digital Cabin Logbook;DDRM|Digital Distance and Radio Magnetic Indicator;'
      'DECEL|Deceleration;DES|Descent;DEST|Destination;DET|Detection, Detector;'
      'DFA|Delayed Flap Approach;DFDR|Digital Flight Data Recorder;DH|Decision Height;'
      'DIR|Direction;DIR TO|Direct To;DISC|Disconnect;DISCH|Discharge;DIST|Distance;'
      'DITS|Digital Information Transfer System;DIV|Diverter;DMC|Display Management Computer;'
      'DME|Distance Measuring Equipment;DMU|Data Management Unit (Aids);DN|Down;'
      'DSDL|Dedicated Serial Data Link;DTG|Distance To Go;DTO|Derated Takeoff;'
      'DU|Display Unit / Documentary Unit;EWD|Engine/Warning Display;'
      'ECAM|Electronic Centralized Aircraft Monitoring;ECAS|Emergency Cockpit Alerting System;'
      'ECB|Electronic Control Box (APU);ECM|Engine Condition Monitoring;ECON|Economic;'
      'ECP|ECAM Control Panel;ECS|Environmental Control System;ECU|Engine Control Unit;'
      'EDP|Engine-Driven Pump;EEC|Electronic Engine Computer;EFB|Electronic Flight Bag;'
      'EFCS|Electronic Flight Control System;EFIS|Electronic Flight Instruments System;'
      'EFOB|Estimated Fuel On Board;EGPWS|Enhanced Ground Proximity Warning System;'
      'EGT|Exhaust Gas Temperature;EIS|Electronic Instruments System;EIU|Engine Interface Unit;'
      'ELAC|Elevator Aileron Computer;ELEC|Electrics;ELT|Emergency Locator Transmitter;'
      'ELEV|Elevator;ELV|Elevation;EMER|Emergency;EMER GEN|Emergency Generator;ENG|Engine;'
      'EO|Engine-Out;EOSID|Engine-Out Standard Instrument Departure;'
      'EPE|Estimated Position Error (equal to EPU);EPR|Engine Pressure Ratio;'
      'EPU|Emergency Power Unit / Estimated Position Uncertainty;EROPS|Extended Range Operation;'
      'ESS|Essential;EST|Estimated;ETA|Estimated Time of Arrival;ETE|Estimated Time Enroute;'
      'ETOPS|Extended Twin Operations;ETP|Equal Time Point;EVMU|Engine Vibration Monitoring Unit;'
      'E/WD|Engine/Warning Display;EXP|Expedite;EXT PWR|External Power;EXTN|Extension;F|Fuel;'
      'FAA|Federal Aviation Administration;FAP|Forward Attendant Panel;F/C|Flight Crew;'
      'F/O|First Officer;FO|First Officer;FAC|Flight Augmentation Computer;'
      'FADEC|Full Authority Digital Engine Control System;FAF|Final Approach Fix;'
      'FAR|Federal Aviation Regulations;FAV|Fan Air Valve;FCDC|Flight Control Data Concentrator;'
      'FCMS|Fuel Control and Monitoring System;FCOM|Flight Crew Operating Manual;'
      'FCU|Flight Control Unit;FD|Flight Director;FDIMU|Flight Data Interface and Management Unit;'
      'FDIU|Flight Data Interface Unit;FDU|Fire Detection Unit;FEP|Final End Point;FF|Fuel Flow;'
      'FG|Flight Guidance;FGC|Flight Guidance Computer;F-G/S|FLS Glide Slope;'
      'FIDS|Fault Isolation and Detection System;FL|Flight Level;FLHV|Fuel Lower Heating Value;'
      'F-LOC|FLS Localizer;FLP|Flap;FLS|FMS Landing System;FLT|Flight;F/CTL|Flight Control;'
      'FLT CTL|Flight Control;FLXTO|Flexible Takeoff;FM|Flight Management;'
      'FMA|Flight Mode Annunciator;FMGC|Flight Management and Guidance Computer;'
      'FMGS|Flight Management and Guidance System;FMS|Flight Management System;FNL|Final;'
      'FOB|Fuel On Board;FOM|Figure Of Merit;FPA|Flight Path Angle;F-PLN|Flight Plan;'
      'FPD|Flight Path Director;FPPU|Feedback Position Pick-off Unit;FPV|Flight Path Vector;'
      'FQI|Fuel Quantity Indication;FQU|Fuel Quantity Unit;FREQ|Frequency;FRT|Front;'
      'FRV|Fuel Return Valve;FU|Fuel Used;FWC|Flight Warning Computer;FWD|Forward;'
      'FWS|Flight Warning System;G/S|Glideslope;GA|Go-Around;'
      'GAPCU|Ground and Auxiliary Power Control Unit;GBAS|Ground Based Augmentation System;'
      'GCU|Generator Control Unit;GDU|Group of Documentary Unit;GEN|Generator;'
      'GES|Ground Earth Station;GLC|Generator Line Contactor;GLS|GBAS / GNSS Landing System;'
      'GMT|Greenwich Mean Time;GND|Ground;GND TEMP|Ground Temperature;'
      'GPCU|Ground Power Control Unit;GPIRS|Global Positioning and Inertial Reference System;'
      'GPS|Global Positioning System;GPWS|Ground Proximity Warning System;GRND|Ground;'
      'GRP|Geographic Reference Point;GRVTY|Gravity;GS|Ground Speed;GW|Gross Weight;'
      'HC|Harness Connector;HCU|Hydraulic Control Unit;HDG|Heading;HDG/S|Heading Selected;'
      'HDL|Handle;HF|High Frequency;HI|High;HLD|Hold;'
      'HM|Holding Pattern with a Manual Termination;HMU|Hydra-Mechanical Unit;'
      'HMS|Heat Management System;HP|High Pressure;HPA|Hectopascal;HPV|High Pressure Valve;'
      'HUD|Head Up Display;HYD|Hydraulic;I/O|Inputs/Outputs;IVP|Input or Intercept Profile;'
      'IAF|Initial Approach Fix;IAS|Indicated Airspeed;'
      'IATA|International Air Transport Association;ICAO|International Civil Aviation Organization;'
      'IDENT|Identification;IDG|Integrated Drive Generator;IFE|In Flight Entertainment;'
      'IFR|Instrument Flight Rules;IGGS|Inert Gas Generation System;IGN|Ignition;'
      'ILS|Instrument Landing System;IM|Inner Marker;IMM|Immediate;INB|Inbound;INBO|Inboard;'
      'INCREM|Increment;INIT|Initialization;INOP|Inoperative;INR|Inner;INST|Instrument;'
      'INTCP|Intercept;INV|Inverter;IP|Intermediate Pressure;IPC|Intermediate Pressure Check valve;'
      'IPPU|Instrumentation Position Pick-off Unit;IR|Inertial Reference;'
      'IRS|Inertial Reference System;ISA|International Standard Atmosphere;'
      'ISDU|Initial System Display Unit;ISIS|Integrated Standby Instrument System;ISOL|Isolation;'
      'ISPSS|In Seat Power Supply System;L/G|Landing Gear;LAF|Load Alleviation Function;'
      'LAT|Latitude;LAT REV|Lateral Revision;LAV|Lavatory;LCD|Liquid Crystal Display;'
      'LCN|Load Classification Number;LDA|Landing Distance Available / Localizer Directional Aid;'
      'LDG|Landing;LDS|Laptop Docking Station;LED|Light Emitting Diode;'
      'LEDU|List of Effective Documentary Units;'
      'LEOEB|List of Effective Operations Engineering Bulletins;'
      'LESS|List of Effective Section/Subsections;LF|Low Frequency;'
      'LGCIU|Landing Gear Control Interface Unit;LGPIU|Landing Gear Position Indicator Unit;'
      'LH|Right-Hand / Left-Hand;LIM|Limitation;LIS|Localizer Inertial Smoothing;LK|Lock;'
      'LL|Latitude/Longitude;LLS|Left-Line Select key;LO|Low;LOC|Localizer;LONG|Longitude;'
      'LP|Low Pressure;LRRA|Low Range Radio Altimeter;LRU|Line Replaceable Unit;LS|Loudspeaker;'
      'LSK|Line Select Key;LT|Light;LTS|Load and Trim Sheet;LVL|Level;LVL/CH|Level Change;'
      'LVR|Lever;LW|Landing Weight;MABH|Minimum Approach Break-off Height;'
      'MAC|Mean Aerodynamic Chord;MAG|Magnetic;MAG DEC|Magnetic Declination;'
      'MAG VAR|Magnetic Variation;MAINT|Maintenance;MAN|Manual;MAP|Missed Approach Point;'
      'MAX|Maximum;MAX CLB|Maximum Climb;MAX DES|Maximum Descent;MAX END|Maximum Endurance;'
      'MC|Master Caution;MCDU|Multipurpose Control and Display Unit;'
      'MCT|Maximum Continuous Thrust;MCU|Modular Concept Unit;MDA|Minimum Descent Altitude;'
      'MDDU|Multifunction Disk Drive Unit;MDH|Minimum Descent Height;MECH|Mechanic;'
      'MEA|Minimum En Route Altitude;MED|Medium;MEL|Minimum Equipment List;'
      'MFA|Memorized Fault Annunciator;MIN|Minimum;MKR|Marker;MLA|Maneuver Load Alleviation;'
      'MLS|Microwave Landing System;MLW|Maximum Landing Weight;MM|Middle Marker;'
      'MMEL|Master Minimum Equipment List;MMO|Maximum Operating Mach;MMR|Multi Mode Receiver;'
      'MN|Mach number;MORA|Minimum Off Route Altitude;'
      'MRIU|Maintenance and Recording Interface Unit;MSA|Minimum Safe Altitude;MSG|Message;'
      'MSL|Mean Sea Level;MSU|Mode Selector Unit;MTBF|Mean Time Between Failure;'
      'MTOW|Maximum Takeoff Weight;MZFW|Maximum Zero Fuel Weight;N/A|Not Applicable;'
      'NA|Not Applicable;N1|Low Pressure Rotor Speed (in %);N2|High Pressure Rotor Speed (in %);'
      'NACA|National Advisory Committee for Aeronautics;NAI|Engine Nacelle Anti-Ice;'
      'NAV|Navigation;NAVAID|Navigation Aid;NCD|Non Computed Data;ND|Navigation Display;'
      'NDB|Non Directional Beacon;NLG|Nose Landing Gear;NORM|Normal;NW|Nosewheel;'
      'NWS|Nosewheel Steering;O/P|Output;OANS|On-board Airport Navigation System;'
      'OAT|Outside Air Temperature;OBRM|On Board Replaceable Module;'
      'OEB|Operations Engineering Bulletin;OFF/R|Off Reset;OFST|Offset;'
      'OIS|Onboard Information System;OIT|Onboard Information Terminal;OM|Outer Marker;OP|Open;'
      'OPP|Opposite;OPS|Operations;OPT|Optimum;OUTB|Outbound;OUTR|Outer;OVBD|Overboard;'
      'OVHD|Overhead;OVHT|Overheat;OVRD|Override;OVSPD|Overspeed;OXY|Oxygen;P/N|Part Number;'
      'PN|Part Number;PA|Passenger Address;P-ALT|Profile Altitude;PAX|Passenger;'
      'PBE|Portable Breathing Equipment;P-CLB|Profile Climb;PCU|Power Control Unit;'
      'P-DES|Profile Descent;PDB|Performance Data Base;PDU|Pilot Display Unit;PERF|Performance;'
      'PES|Passenger Entertainment System;PF|Pilot Flying;PFC|Porous Friction Course;'
      'PFD|Primary Flight Display;PHC|Probes Heat Computer;P-MACH|Profile Mach;'
      'PM|Pilot Monitoring;PNL|Panel;POB|Pressure Off Brake;POS|Position;PPOS|Present Position;'
      'PPU|Position Pick-off Unit;PR|Pressure;PRED|Prediction;PRESS|Pressure, Pressurization;'
      'PROC|Procedure;PROC T|Procedure Turn;PROF|Profile;PROG|Progress;PROTEC|Protection;'
      'P-SPEED|Profile Speed;PSL|Product Structure Level;PSU|Passenger Service Unit;PT|Point;'
      'PTR|Printer;PTT|Push To Talk;PTU|Power Transfer Unit (Hydraulic);PVI|Paravisual Indicator;'
      'PWR|Power;PWS|Predictive Windshear System;QAR|Quick Access Recorder;'
      'QFE|Field Elevation Atmosphere Pressure;QFU|Runway Heading;'
      'QNE|Sea Level Standard Atmosphere Pressure (1013 hPa);QNH|Sea Level Atmosphere Pressure;'
      'QRH|Quick Reference Handbook;QT|Quart (US);QTY|Quantity;R|Radio/Inertial;'
      'RA|Radio Altimeter / Resolution Advisory;RACC|Rotor Active Clearance Control;RAD|Radio;'
      'RAIM|Receiver Autonomous Integrity Monitoring;RAT|Ram Air Turbine;RATC|Remote ATC Box;'
      'RCDR|Recorder;RCL|Recall;RCVR|Receiver;REAC|Reactive;REC|Recommended;RED|Reduction;'
      'REG|Regulation;REL|Release;REV|Reverse;RH|Right-Hand;RLSK|Right Line Select Key;'
      'RMI|Radio Magnetic Indicator;RMP|Radio Management Panel;RNAV|Area Navigation;RNG|Range;'
      'RNP|Required Navigation Performance;ROP|Runway Overrun Protection;'
      'ROPS|Runway Overrun Prevention System;ROW|Runway Overrun Warning;'
      'RPCU|Residual Pressure Control Unit;RPM|Revolution Per Minute;RPTG|Repeating;'
      'RQRD|Required;RSV|Reserves;RTE|Route;RTL|Rudder Travel Limit;RTO|Rejected Takeoff;'
      'RTOW|Regulatory Takeoff Weight;RUD|Rudder;RVSM|Reduced Vertical Separation Minimum;'
      'RWY|Runway;S|South;S/C|Step Climb;S/D|Step Descent / Shut Down;S/F|Slats/Flaps;'
      'S/N|Serial Number;SN|Serial Number;'
      'SAAAR|Special Aircrew and Aircraft Authorization Required;SAT|Static Air Temperature;'
      'SATCOM|Satellite Communication;SC|Single Chime;SCP|Software Control Panel;'
      'SD|System Display;SDAC|System Data Acquisition Concentrator;'
      'SDCU|Smoke Detection Control Unit;SDF|Simplified Directional Facility;'
      'SEC|Spoiler Elevator Computer;SEL|Selector;SFCC|Slat/Flap Control Computer;'
      'SFE|Seller-Furnished Equipment;SID|Standard Instrument Departure;SIM|Simulation;SLT|Slat;'
      'SPD|Speed;SPD LIM|Speed Limit;SPLR|Spoiler;SRS|Speed Reference System;'
      'STAR|Standard Terminal Arrival Route;STAT|Static;STAT INV|Static Inverter;STBY|Standby;'
      'STD|Standard;STEER|Steering;STRG|Steering;STS|Status;SWTG|Switching;SYNC|Synchronize;'
      'SYS|System;T.O|Takeoff;T/O|Takeoff;TO|Takeoff;T/C|Top of Climb;T/D|Top of Descent;'
      'TA|Traffic Advisory;TAC|Taxiing Aid Camera;TACAN|Tactical Air Navigation;TACT|Tactical;'
      'TAS|True Air Speed;TAT|Total Air Temperature;TAU|Time to intercept;'
      'TAWS|Terrain Awareness and Warning System;TBC|To Be Confirmed;TBD|To Be Determined;'
      'TCAS|Traffic Alert and Collision Avoidance System;TDU|Temporary Documentary Unit;'
      'TEMP|Temperature;TFTS|Terrestrial Flight Telephone System;TGT|Target;THR|Thrust;'
      'THS|Trimmable Horizontal Stabilizer;TK|Tank / Track angle;TKE|Track Angle Error;'
      'TLA|Throttle Lever Angle;TLU|Travel Limitation Unit;TMR|Timer;TOGA|Takeoff-Go-Around;'
      'TOGW|Takeoff Gross Weight;TOW|Takeoff Weight;T-P|Turn Point;'
      'TPIS|Tire Pressure Indicating System;TR|Transformer Rectifier;T-R|Transmitter-Receiver;'
      'TRANS|Transition;TRK|Track;TROPO|Tropopause;TRU|Transformer Rectifier Unit;TRV|Travel;'
      'TSM|Trouble Shooting Manual;TTG|Time to Go;TVMC|Minimum Control Speed Temperature;'
      'TWY|Taxiway;UFD|Unit Fault Data;ULB|Underwater Locator Beacon;UNLK|Unlock;UP|Up, Upper;'
      'UTC|Universal Coordinated Time;V/S|Vertical Speed;V1|Decision Speed;'
      'V2|Takeoff Safety Speed;VAPP|Approach Speed;VBV|Variable Bypass Valve;'
      'VC|Calibrated airspeed;VDEV|Vertical Deviation;VEL|Velocity;VERT|Vertical;'
      'VERT REV|Vertical Revisor;VFE|Maximum Speed for each Flap configuration;VFEN|IVFE Next;'
      'VFTO|Final Takeoff Speed;VHF|Very High Frequency;VHV|Very High Voltage;VIB|Vibration;'
      'VIP|Vertical Intersection Point;VLE|Maximum Landing Gear Extended Speed;'
      'VLS|Lowest Selectable Speed;VLV|Valve;VM|Maneuvering Speed;VMAX|Maximum Allowable Speed;'
      'VMCA|Minimum Control Speed in the Air;VMCG|Minimum Control Speed on Ground;'
      'VMCL|Minimum Control Speed at Landing;VMIN|Minimum Operating Speed;'
      'VMO|Maximum Operating Speed;VMU|Minimum Unstick Speed;VOR|VHF Omnidirectional Range;'
      'VOR-D|VOR-DME;VR|Rotation Speed;VREF|Landing Reference Speed;VSI|Vertical Speed Indicator;'
      'VSV|Variable Stator Vane;VU|Visual Unit;WAI|Wing Anti-Ice;WARN|Warning;'
      'WBC|Weight and Balance Computer;WBS|Weight and Balance System;'
      'WGD|Windshield Guidance Display;WHC|Window Heat Computer;WNDW|Window;WPT|Waypoint;'
      'WSHLD|Windshield;WT|Weight;WTB|Wing Tip Brake;WXR|Weather Radar;XBLD|Crossbleed;'
      'XCVR|Transceiver;XFR|Transfer;XMTR|Transmitter;XPDR|Transponder;XTK|Crosstrack Error;'
      'ZFCG|Zero Fuel Center of Gravity;ZFW|Zero Fuel Weight;'
      'ZFWCG|Zero Fuel Weight Center of Gravity field';
}
