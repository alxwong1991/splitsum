import {
  Body,
  Controller,
  Delete,
  Get,
  Header,
  Headers,
  HttpCode,
  Param,
  ParseUUIDPipe,
  Post,
  Put,
  Query,
} from '@nestjs/common';
import {
  ApiBadRequestResponse,
  ApiBearerAuth,
  ApiConflictResponse,
  ApiCreatedResponse,
  ApiHeader,
  ApiNotFoundResponse,
  ApiNoContentResponse,
  ApiOkResponse,
  ApiOperation,
  ApiTags,
  ApiUnauthorizedResponse,
} from '@nestjs/swagger';
import { CurrentUser } from '../auth/decorators/current-user.decorator';
import { UserResponseDto } from '../users/dto/user-response.dto';
import { BillsService } from './bills.service';
import { BillResponseDto } from './dto/bill-response.dto';
import { CreateBillDto } from './dto/create-bill.dto';
import { DeleteBillQueryDto } from './dto/delete-bill-query.dto';
import { UpdateBillDto } from './dto/update-bill.dto';

@ApiTags('Bills')
@ApiBearerAuth()
@ApiUnauthorizedResponse({ description: 'Authentication required.' })
@Controller('groups/:groupId/bills')
export class BillsController {
  constructor(private readonly bills: BillsService) {}

  @Post()
  @Header('Cache-Control', 'no-store')
  @ApiOperation({
    summary: 'Create an equally split HKD bill',
    description:
      'Group owners and active accepted members can create bills. ' +
      'Other active members and the owner receive an in-app notification. ' +
      'Only the owner can edit or delete bills.',
  })
  @ApiHeader({
    name: 'Idempotency-Key',
    required: true,
    description:
      'Unique retry key, 1-128 letters, digits, or . _ : - characters.',
  })
  @ApiCreatedResponse({ type: BillResponseDto })
  @ApiBadRequestResponse({
    description: 'Invalid bill, participants, or retry key.',
  })
  @ApiNotFoundResponse({ description: 'Group not found.' })
  @ApiConflictResponse({ description: 'Retry key used for different input.' })
  create(
    @CurrentUser() user: UserResponseDto,
    @Param('groupId', ParseUUIDPipe) groupId: string,
    @Headers('idempotency-key') key: string | undefined,
    @Body() body: CreateBillDto,
  ) {
    return this.bills.create(user.id, groupId, key, body);
  }

  @Get()
  @Header('Cache-Control', 'no-store')
  @ApiOperation({ summary: 'List a group’s bill history' })
  @ApiOkResponse({ type: BillResponseDto, isArray: true })
  @ApiNotFoundResponse({ description: 'Group not found.' })
  list(
    @CurrentUser() user: UserResponseDto,
    @Param('groupId', ParseUUIDPipe) groupId: string,
  ) {
    return this.bills.list(user.id, groupId);
  }

  @Get(':billId')
  @Header('Cache-Control', 'no-store')
  @ApiOperation({ summary: 'Get bill details and shares' })
  @ApiOkResponse({ type: BillResponseDto })
  @ApiNotFoundResponse({ description: 'Bill not found.' })
  detail(
    @CurrentUser() user: UserResponseDto,
    @Param('groupId', ParseUUIDPipe) groupId: string,
    @Param('billId', ParseUUIDPipe) billId: string,
  ) {
    return this.bills.detail(user.id, groupId, billId);
  }

  @Put(':billId')
  @Header('Cache-Control', 'no-store')
  @ApiOperation({
    summary: 'Replace a bill and recalculate its equal shares',
    description:
      'Owner only. Supply all bill fields and expectedVersion from the latest response. ' +
      'Blocked if any settlement has ever existed in the group. ' +
      'A successful edit increments version; retrying with the old version returns 409.',
  })
  @ApiOkResponse({ type: BillResponseDto })
  @ApiBadRequestResponse({
    description: 'Invalid bill, participants, or version.',
  })
  @ApiNotFoundResponse({ description: 'Group or active bill not found.' })
  @ApiConflictResponse({
    description: 'Stale version or settlement history locks this bill.',
  })
  update(
    @CurrentUser() user: UserResponseDto,
    @Param('groupId', ParseUUIDPipe) groupId: string,
    @Param('billId', ParseUUIDPipe) billId: string,
    @Body() body: UpdateBillDto,
  ) {
    return this.bills.update(user.id, groupId, billId, body);
  }

  @Delete(':billId')
  @HttpCode(204)
  @Header('Cache-Control', 'no-store')
  @ApiOperation({
    summary: 'Soft-delete a bill and remove it from outstanding balances',
    description:
      'Owner only. Requires expectedVersion query parameter. Blocked after any settlement ' +
      'has existed in the group. Retrying deletion of the same deleted bill returns 204.',
  })
  @ApiNoContentResponse({ description: 'Bill deleted, or already deleted.' })
  @ApiBadRequestResponse({ description: 'Invalid bill ID or expectedVersion.' })
  @ApiNotFoundResponse({ description: 'Group or bill not found.' })
  @ApiConflictResponse({
    description: 'Stale version or settlement history locks this bill.',
  })
  remove(
    @CurrentUser() user: UserResponseDto,
    @Param('groupId', ParseUUIDPipe) groupId: string,
    @Param('billId', ParseUUIDPipe) billId: string,
    @Query() query: DeleteBillQueryDto,
  ) {
    return this.bills.remove(user.id, groupId, billId, query.expectedVersion);
  }
}
