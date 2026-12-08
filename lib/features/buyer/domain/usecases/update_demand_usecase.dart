import '../../../../core/models/models.dart';
import '../../data/models/update_demand_request_model.dart';
import '../../data/repositories/buyer_repository_impl.dart';
import '../repositories/buyer_repository.dart';

class UpdateDemandUseCase {
  final BuyerRepository repository;

  UpdateDemandUseCase([BuyerRepository? repository])
      : repository = repository ?? BuyerRepositoryImpl();

  Future<DemandPost> call({
    required String demandId,
    required UpdateDemandRequestModel request,
    String? token,
  }) async {
    return await repository.updateDemand(
      demandId: demandId,
      request: request,
      token: token,
    );
  }
}
