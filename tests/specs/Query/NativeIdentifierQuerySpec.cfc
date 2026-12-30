component extends="testbox.system.BaseSpec" {

    function run() {
        describe( "native identifiers in query builder clauses", function() {
            it( "applies separators only outside explicit identifiers", function() {
                var builder = postgres()
                    .from( "Sales.""User Accounts"" AS ""User AS Alias""" )
                    .select( """User AS Alias"".""First, Name"" AS ""Label AS Text"", UserID" )
                    .groupBy( """User AS Alias"".""First, Name"", UserID" )
                    .orderBy( """Label AS Text"" desc, ""Name|Sort""|asc, ""First, Name""|desc" );

                expect( builder.getTableName() ).toBeWithCase( "Sales.""User Accounts""" );
                expect( builder.getAlias() ).toBeWithCase( """User AS Alias""" );
                expect( builder.toSQL() ).toBeWithCase(
                    "SELECT ""User AS Alias"".""First, Name"" AS ""Label AS Text"", ""userid"" FROM ""sales"".""User Accounts"" AS ""User AS Alias"" GROUP BY ""User AS Alias"".""First, Name"", ""userid"" ORDER BY ""Label AS Text"" DESC, ""Name|Sort"" ASC, ""First, Name"" DESC"
                );
            } );

            it( "preserves bracketed lists and escapes their delimiters once", function() {
                var builder = new qb.models.Query.QueryBuilder(
                    grammar = new qb.models.Grammars.SqlServerGrammar().setIdentifierMode( "native" )
                );
                builder
                    .from( "[Table AS Data]" )
                    .select( "[First]], Last], [Title]" )
                    .orderBy( "[First]], Last] desc" );
                expect( builder.toSQL() ).toBeWithCase(
                    "SELECT [First]], Last], [Title] FROM [Table AS Data] ORDER BY [First]], Last] DESC"
                );
            } );

            it( "retains quoted names during clone and alias rewrites", function() {
                var original = postgres()
                    .from( "Users AS ""User.Ref""" )
                    .select( """User.Ref"".""First.Name"" AS ""Display.Name""" )
                    .where( """User.Ref"".""User.Id""", 2 );
                var renamed = original.clone().withAlias( """Member.Ref""" );
                expect( renamed.toSQL() ).toBeWithCase(
                    "SELECT ""Member.Ref"".""First.Name"" AS ""Display.Name"" FROM ""users"" AS ""Member.Ref"" WHERE ""Member.Ref"".""User.Id"" = ?"
                );
                expect( original.toSQL() ).toBeWithCase(
                    "SELECT ""User.Ref"".""First.Name"" AS ""Display.Name"" FROM ""users"" AS ""User.Ref"" WHERE ""User.Ref"".""User.Id"" = ?"
                );
            } );

            it( "keeps quoted arrows literal while respecting path keys and explicit aliases", function() {
                var formatted = [];
                var builder = postgres()
                    .setColumnFormatter( function( name ) {
                        formatted.append( name );
                        return name;
                    } )
                    .from( "Users AS ""User->Ref""" )
                    .select( """User->Ref"".""Name->Key"", ""User->Ref"".""Data AS Field""->FirstName AS ""Text AS Value""" );
                expect( builder.toSQL() ).toBeWithCase(
                    "SELECT ""User->Ref"".""Name->Key"", ""User->Ref"".""Data AS Field""->>'FirstName' AS ""Text AS Value"" FROM ""users"" AS ""User->Ref"""
                );
                expect( formatted ).toBe( [ """User->Ref"".""Name->Key""", """User->Ref"".""Data AS Field""" ] );
            } );

            it( "keeps Quick qualifiers containing arrows separate from JSON paths", function() {
                var builder = postgres()
                    .from( "Seasons comp->Season" )
                    .select( "comp->Season.""Details->Data""->DisplayName AS ""DisplayName""" );

                expect( builder.toSQL() ).toBeWithCase(
                    "SELECT ""comp->season"".""Details->Data""->>'DisplayName' AS ""DisplayName"" FROM ""seasons"" AS ""comp->season"""
                );
            } );

            it( "preserves the original keys of writes and quoted punctuation in returning lists", function() {
                var builder = postgres().from( "Users" ).returning( "Users.""User.Id"", ""Display, Name""" );
                var values = {};
                values[ "Users.""First.Name""" ] = "Ada";
                expect( builder.insert( values, {}, true ) ).toBeWithCase(
                    "INSERT INTO ""users"" (""First.Name"") VALUES (?) RETURNING ""User.Id"", ""Display, Name"""
                );
                expect( builder.getBindings()[ 1 ].value ).toBeWithCase( "Ada" );
                expect( builder.update( values, {}, true ) ).toBeWithCase(
                    "UPDATE ""users"" SET ""First.Name"" = ? RETURNING ""User.Id"", ""Display, Name"""
                );
                expect( builder.getRawBindings().update[ 1 ].value ).toBeWithCase( "Ada" );
            } );

            it( "rejects writes to the same physical name before binding any values", function() {
                var builder = postgres().from( "Users" );
                var values = {};
                values[ "firstName" ] = "one";
                values[ """firstname""" ] = "two";
                expect( function() {
                    builder.insert( values, {}, true );
                } ).toThrow( type = "DuplicateWriteColumn" );
                expect( builder.getBindings() ).toBeEmpty();

                structDelete( values, """firstname""" );
                values[ """firstName""" ] = "two";
                expect( builder.insert( values, {}, true ) ).toBeWithCase(
                    "INSERT INTO ""users"" (""firstName"", ""firstname"") VALUES (?, ?)"
                );
            } );

            it( "preserves a derived table alias and CTE names and columns", function() {
                var source = postgres().from( "Users" ).select( "userID" );
                var derived = postgres().fromSub( """Recent Users""", source ).select( """Recent Users"".userID" );
                expect( derived.toSQL() ).toBeWithCase(
                    "SELECT ""Recent Users"".""userid"" FROM (SELECT ""userid"" FROM ""users"") AS ""Recent Users"""
                );
                var builder = postgres()
                    .with( """Id.List""", source, [ """User,Id""" ] )
                    .from( """Id.List""" )
                    .select( """User,Id""" );
                expect( builder.toSQL() ).toBeWithCase(
                    "WITH ""Id.List"" (""User,Id"") AS (SELECT ""userid"" FROM ""users"") SELECT ""User,Id"" FROM ""Id.List"""
                );
            } );

            it( "wraps join aliases without scanning compiled subquery text", function() {
                var source = postgres().from( "Events" ).selectRaw( "1 AS ""User.Id"", '[' AS marker" );
                var builder = postgres()
                    .from( "Users AS ""Root User""" )
                    .joinSub(
                        """Event Rows""",
                        source,
                        """Root User"".UserID",
                        "=",
                        """Event Rows"".""User.Id"""
                    )
                    .crossJoinSub( """More Events""", source );
                expect( builder.toSQL() ).toBeWithCase(
                    "SELECT * FROM ""users"" AS ""Root User"" INNER JOIN (SELECT 1 AS ""User.Id"", '[' AS marker FROM ""events"") AS ""Event Rows"" ON ""Root User"".""userid"" = ""Event Rows"".""User.Id"" CROSS JOIN (SELECT 1 AS ""User.Id"", '[' AS marker FROM ""events"") AS ""More Events"""
                );
            } );

            it( "preserves delimited conflict targets and assignments during upserts", function() {
                var row = {};
                row[ """First.Name""" ] = "Ada";
                row[ """User.Id""" ] = 1;
                var sql = postgres()
                    .from( "Users" )
                    .upsert(
                        values = row,
                        target = """User.Id""",
                        update = [ """First.Name""" ],
                        toSql = true
                    );
                expect( sql ).toBeWithCase(
                    "INSERT INTO ""users"" (""First.Name"", ""User.Id"") VALUES (?, ?) ON CONFLICT (""User.Id"") DO UPDATE SET ""First.Name"" = EXCLUDED.""First.Name"""
                );
            } );

            it( "keeps the original JSON key when compiling a bulk write", function() {
                var builder = new qb.models.Query.QueryBuilder(
                    grammar = new qb.models.Grammars.SqlServerGrammar().setIdentifierMode( "native" )
                );
                var row = {};
                row[ "Users.[First.Name]" ] = "Ada";
                var sql = builder.from( "Users" ).insertBulk( values = [ row ], toSql = true );
                expect( sql[ 1 ] ).toBeWithCase(
                    "INSERT INTO [Users] ([First.Name]) SELECT [First.Name] FROM OPENJSON(?) WITH ([First.Name] NVARCHAR(MAX) '$.""Users.[First.Name]""')"
                );
                expect( deserializeJSON( builder.getBindings()[ 1 ].value )[ 1 ][ "Users.[First.Name]" ] ).toBeWithCase( "Ada" );
            } );

            it( "does not silently merge differently quoted keys in deferred updates", function() {
                var first = {};
                first[ """firstName""" ] = "Ada";
                var second = {};
                second[ """firstname""" ] = "Grace";
                var builder = postgres().from( "Users" ).addUpdate( first );
                expect( function() {
                    builder.addUpdate( second );
                } ).toThrow( type = "DuplicateWriteColumn" );
                expect( builder.update( {}, {}, true ) ).toBeWithCase( "UPDATE ""users"" SET ""firstName"" = ?" );
            } );

            it( "leaves raw SQL and bound strings outside identifier parsing", function() {
                var builder = postgres()
                    .fromRaw( """Mixed.Table"" AS t" )
                    .selectRaw( "t.""First, Name"" AS ""Display Name""" )
                    .whereIn( "UserName", [ """Unclosed", "A,B" ] );
                expect( builder.toSQL() ).toBeWithCase(
                    "SELECT t.""First, Name"" AS ""Display Name"" FROM ""Mixed.Table"" AS t WHERE ""username"" IN (?, ?)"
                );
                expect( builder.getBindings()[ 1 ].value ).toBeWithCase( """Unclosed" );
                expect( builder.getBindings()[ 2 ].value ).toBeWithCase( "A,B" );
            } );

            it( "rejects single-quoted literals before parsing table aliases, lists and order directions", function() {
                expect( function() {
                    postgres().from( "'First Name'" ).toSQL();
                } ).toThrow( type = "QBInvalidIdentifier" );
                expect( function() {
                    postgres().select( "'Last, First'" ).toSQL();
                } ).toThrow( type = "QBInvalidIdentifier" );
                expect( function() {
                    postgres().orderBy( "'Last Name'" ).toSQL();
                } ).toThrow( type = "QBInvalidIdentifier" );
                expect(
                    postgres()
                        .from( "O'Brien" )
                        .select( "O'Carroll, FirstName" )
                        .toSQL()
                ).toBeWithCase( "SELECT ""o'carroll"", ""firstname"" FROM ""o'brien""" );
            } );
        } );
    }

    private any function postgres() {
        return new qb.models.Query.QueryBuilder(
            grammar = new qb.models.Grammars.PostgresGrammar().setIdentifierMode( "native" )
        );
    }

}
