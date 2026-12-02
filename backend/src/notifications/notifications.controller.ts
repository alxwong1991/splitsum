import {
  Controller,
  Delete,
  Get,
  Header,
  HttpCode,
  HttpStatus,
  Param,
  ParseUUIDPipe,
  Patch,
  Query,
} from '@nestjs/common';
import {
  ApiBadRequestResponse,
  ApiBearerAuth,
  ApiConflictResponse,
  ApiNoContentResponse,
  ApiNotFoundResponse,
  ApiOkResponse,
  ApiOperation,
  ApiTags,
  ApiUnauthorizedResponse,
} from '@nestjs/swagger';
import { CurrentUser } from '../auth/decorators/current-user.decorator';
import { UserResponseDto } from '../users/dto/user-response.dto';
import { ListNotificationsQueryDto } from './dto/list-notifications-query.dto';
import {
  NotificationPageResponseDto,
  NotificationResponseDto,
  UnreadCountResponseDto,
} from './dto/notification-response.dto';
import { NotificationsService } from './notifications.service';

@ApiTags('Notifications')
@ApiBearerAuth()
@ApiUnauthorizedResponse({ description: 'Authentication required.' })
@Controller('notifications')
export class NotificationsController {
  constructor(private readonly notifications: NotificationsService) {}

  @Get()
  @Header('Cache-Control', 'no-store')
  @ApiOperation({ summary: 'List your notifications, newest first' })
  @ApiOkResponse({ type: NotificationPageResponseDto })
  @ApiBadRequestResponse({ description: 'Invalid pagination query.' })
  @ApiNotFoundResponse({
    description: 'Cursor notification not found in your inbox.',
  })
  list(
    @CurrentUser() user: UserResponseDto,
    @Query() query: ListNotificationsQueryDto,
  ) {
    return this.notifications.list(user.id, query);
  }

  @Get('unread-count')
  @Header('Cache-Control', 'no-store')
  @ApiOperation({ summary: 'Count your unread notifications' })
  @ApiOkResponse({ type: UnreadCountResponseDto })
  unreadCount(@CurrentUser() user: UserResponseDto) {
    return this.notifications.unreadCount(user.id);
  }

  @Patch(':notificationId/read')
  @Header('Cache-Control', 'no-store')
  @ApiOperation({
    summary: 'Mark your notification as read without changing the invitation',
  })
  @ApiOkResponse({ type: NotificationResponseDto })
  @ApiBadRequestResponse({ description: 'Invalid notification ID.' })
  @ApiNotFoundResponse({ description: 'Notification not found.' })
  markRead(
    @CurrentUser() user: UserResponseDto,
    @Param('notificationId', ParseUUIDPipe) notificationId: string,
  ) {
    return this.notifications.markRead(user.id, notificationId);
  }

  @Delete(':notificationId')
  @HttpCode(HttpStatus.NO_CONTENT)
  @Header('Cache-Control', 'no-store')
  @ApiOperation({
    summary: 'Permanently delete one of your read notifications',
    description: 'Does not change the related invitation or bill.',
  })
  @ApiNoContentResponse({ description: 'Read notification deleted.' })
  @ApiBadRequestResponse({ description: 'Invalid notification ID.' })
  @ApiNotFoundResponse({ description: 'Notification not found in your inbox.' })
  @ApiConflictResponse({
    description: 'Mark the notification as read before deleting it.',
  })
  remove(
    @CurrentUser() user: UserResponseDto,
    @Param('notificationId', ParseUUIDPipe) notificationId: string,
  ) {
    return this.notifications.remove(user.id, notificationId);
  }
}
