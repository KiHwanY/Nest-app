import 'package:nest/core/backend/offline_error.dart';
import 'package:nest/features/groups/domain/group_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

GroupFailureException toGroupFailure(Object error) => GroupFailureException(
  switch (error) {
    GroupFailureException(:final failure) => failure,
    _ when isOfflineError(error) => GroupFailure.offline,
    PostgrestException(message: 'not_authenticated') => GroupFailure.signedOut,
    PostgrestException(message: 'not_allowed') => GroupFailure.notAllowed,
    PostgrestException(message: 'owner_must_transfer') =>
      GroupFailure.ownerMustTransfer,
    PostgrestException(message: 'limit_reached') => GroupFailure.limitReached,
    _ => GroupFailure.unknown,
  },
);
