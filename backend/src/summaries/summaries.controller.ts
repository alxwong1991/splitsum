import { Controller, Get, Header, Param, ParseUUIDPipe } from '@nestjs/common';
import {
  ApiBadRequestResponse,
  ApiBearerAuth,
  ApiNotFoundResponse,
  ApiOkResponse,
  ApiOperation,
  ApiTags,
  ApiUnauthorizedResponse,
} from '@nestjs/swagger';
import { CurrentUser } from '../auth/decorators/current-user.decorator';
import { UserResponseDto } from '../users/dto/user-response.dto';
import { GroupSummaryResponseDto } from './dto/group-summary-response.dto';
import { SummariesService } from './summaries.service';

@ApiTags('Summaries')
@ApiBearerAuth()
@ApiUnauthorizedResponse({ description: 'Authentication required.' })
@Controller('groups/:groupId/summary')
export class SummariesController {
  constructor(private readonly summaries: SummariesService) {}

  @Get()
  @Header('Cache-Control', 'no-store')
  @ApiOperation({
    summary: 'Generate a plain-text group summary for sharing',
    description:
      'Available to the owner and active accepted members. Returns a consistent snapshot; does not create a public link or send anything.',
  })
  @ApiOkResponse({ type: GroupSummaryResponseDto })
  @ApiBadRequestResponse({ description: 'Invalid group ID.' })
  @ApiNotFoundResponse({
    description: 'Group not found or access unavailable.',
  })
  group(
    @CurrentUser() user: UserResponseDto,
    @Param('groupId', ParseUUIDPipe) groupId: string,
  ): Promise<GroupSummaryResponseDto> {
    return this.summaries.group(user.id, groupId);
  }
}
