import 'package:nest/features/auth/domain/auth_repository.dart';

extension AuthFailureMessage on AuthFailure {
  String get message => switch (this) {
    AuthFailure.offline => '인터넷에 연결한 뒤 다시 시도해 주세요',
    AuthFailure.invalidCode => '코드가 틀렸거나 만료됐어요',
    AuthFailure.rateLimited => '요청이 많아요. 잠시 후 다시 시도해 주세요',
    AuthFailure.unknown => '문제가 생겼어요. 잠시 후 다시 시도해 주세요',
  };
}
