import '../../data/repositories/buyer_repository_impl.dart';
import '../repositories/buyer_repository.dart';

class DeleteDemandUseCase {
  final BuyerRepository repository;

  DeleteDemandUseCase([BuyerRepository? repository])
      : repository = repository ?? BuyerRepositoryImpl();

  Future<bool> call({
    required String demandId,
    String? token,
  }) async {
    return await repository.deleteDemand(
      demandId: demandId,
      token: token,
    );
  }
}
