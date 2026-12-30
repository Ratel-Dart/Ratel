import 'dart:io';

import 'package:ratel/ratel.dart';

import '../dtos/article_input.dart';
import '../entities/article.dart';
import '../repositories/article_repository.dart';

@Controller('/articles')
class ArticlesController {
  ArticlesController(this.articles);

  final ArticleRepository articles;

  @Get('/')
  Future<List<Article>> list() => articles.feed();

  @Post('/')
  Future<Response<Article>> create(@Body() ArticleInput input) async {
    final article = await articles
        .insert(Article(title: input.title, authorId: input.authorId));
    return Response.json(statusCode: HttpStatus.created, data: article);
  }
}
