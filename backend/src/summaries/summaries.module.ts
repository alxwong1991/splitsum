import { Module } from '@nestjs/common';
import { DatabaseModule } from '../database/database.module';
import { SummariesController } from './summaries.controller';
import { SummariesService } from './summaries.service';

@Module({
  imports: [DatabaseModule],
  controllers: [SummariesController],
  providers: [SummariesService],
})
export class SummariesModule {}
