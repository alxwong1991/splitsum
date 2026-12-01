import { ApiProperty } from '@nestjs/swagger';
import { Type } from 'class-transformer';
import { IsInt, Max, Min } from 'class-validator';

export class DeleteBillQueryDto {
  @ApiProperty({
    minimum: 1,
    maximum: 2_147_483_647,
    description: 'Version from the latest bill response.',
  })
  @Type(() => Number)
  @IsInt()
  @Min(1)
  @Max(2_147_483_647)
  expectedVersion: number;
}
