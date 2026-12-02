import { ApiProperty } from '@nestjs/swagger';

export class GroupSummaryResponseDto {
  @ApiProperty({ format: 'uuid' })
  groupId: string;

  @ApiProperty({ enum: ['HKD'] })
  currency: 'HKD';

  @ApiProperty({ type: String, format: 'date-time' })
  generatedAt: string;

  @ApiProperty({
    description:
      'Plain-text group snapshot for review and sharing. Contains group-visible names and financial amounts, not private account information.',
  })
  text: string;
}
