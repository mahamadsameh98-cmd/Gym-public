import '../data/api_client.dart';
import '../data/mock_api_client.dart';

/// The catalogue bundled in the app, as a source for the platform's seed.
///
/// One function, so nothing else in the app reaches for the mock client
/// directly: when the catalogue is read from Firestore everywhere, the seed is
/// the only thing that still needs the bundled list, and it is here by name.
ApiClient mockCatalogueSource() => MockApiClient();
