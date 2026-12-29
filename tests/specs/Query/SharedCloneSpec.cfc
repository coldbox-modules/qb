component extends="testbox.system.BaseSpec" {

    function run() {
        describe( "shared query snapshots", function() {
            for ( var dialect in [ "SqlServer", "Postgres", "MySQL" ] ) {
                it(
                    title = "isolates #dialect# CTE aliases across a child and two owners",
                    data = { dialect: dialect },
                    body = function( data ) {
                        var root = new qb.models.Query.QueryBuilder(
                            grammar = createObject( "component", "qb.models.Grammars.#data.dialect#Grammar" ).init()
                        );
                        var child = root
                            .newQuery()
                            .from( "seed" )
                            .with(
                                "seed",
                                root.newQuery()
                                    .from( "items" )
                                    .select( "a.id" )
                                    .where( "active", 1 )
                            );
                        var first = root
                            .newQuery()
                            .from( "accounts AS a" )
                            .whereExists( child );
                        var second = root
                            .newQuery()
                            .from( "accounts AS a" )
                            .whereExists( child );
                        var original = first.toSQL();
                        var childSQL = child.toSQL();
                        var hoisted = data.dialect == "SqlServer";
                        expect( first.getCommonTables() ).toHaveLength( hoisted ? 1 : 0 );
                        expect( first.getWheres()[ 1 ].query.getCommonTables() ).toHaveLength( hoisted ? 0 : 1 );
                        first.withAlias( "changed" );
                        expect( first.toSQL() ).toInclude(
                            root.getGrammar().wrapColumn( root.mapToColumnType( "changed.id" ) )
                        );
                        expect( second.toSQL() ).toBe( original );
                        expect( child.toSQL() ).toBe( childSQL );
                        expect( first.getBindings().map( ( binding ) => binding.value ) ).toBe( [ 1 ] );
                    }
                );
            }

            for ( var omitWheres in [ false, true ] ) {
                it(
                    title = "isolates changes on either side of a clone (omitWheres=#omitWheres#)",
                    data = { omitWheres: omitWheres },
                    body = function( data ) {
                        var root = new qb.models.Query.QueryBuilder(
                            grammar = new qb.models.Grammars.SqlServerGrammar()
                        );
                        var live = root
                            .newQuery()
                            .from( "scores" )
                            .select( "a.score" );
                        var source = root
                            .from( "accounts AS a" )
                            .with(
                                "seed",
                                root.newQuery()
                                    .from( "items" )
                                    .select( "a.seed_id" )
                                    .where( "active", 1 )
                            )
                            .subSelect(
                                "child",
                                root.newQuery()
                                    .from( "children" )
                                    .select( "a.child_id" )
                            )
                            .join(
                                "teams",
                                "a.team_id",
                                "=",
                                "teams.id"
                            )
                            .where( "a.id", 2 )
                            .union(
                                root.newQuery()
                                    .from( "archives" )
                                    .select( "a.archive_id" )
                            )
                            .addUpdate( { score: live } );
                        var original = source.toSQL();
                        var copy = data.omitWheres ? source.cloneWithoutWheres() : source.clone();
                        expect( copy.getWheres() ).toHaveLength( data.omitWheres ? 0 : 1 );
                        live.where( "id", 4 );
                        expect( copy.getUpdates().score.getWheres() ).toBeEmpty();
                        var originalUpdate = live.toSQL();
                        copy.withAlias( "changed" )
                            .where( "enabled", 3 )
                            .addUpdate( { enabled: true } );
                        var copiedSQL = copy.toSQL();
                        for (
                            var field in [
                                "seed_id",
                                "child_id",
                                "team_id",
                                "archive_id"
                            ]
                        ) {
                            expect( copiedSQL ).toInclude( "[changed].[#field#]" );
                        }
                        expect( copy.getUpdates().score.toSQL() ).toInclude( "[changed].[score]" );
                        expect( source.toSQL() ).toBe( original );
                        expect( source.getBindings().map( ( binding ) => binding.value ) ).toBe( [ 1, 2 ] );
                        expect( source.getUpdates() ).notToHaveKey( "enabled" );
                        expect( live.toSQL() ).toBe( originalUpdate );
                        live.whereNull( "deleted_at" );
                        source
                            .withAlias( "other" )
                            .where( "category", 5 )
                            .addUpdate( { score: 0 } );
                        expect( copy.toSQL() ).toBe( copiedSQL );
                        expect( copy.getUpdates().score.getWheres() ).toBeEmpty();
                        expect( copy.getBindings().map( ( binding ) => binding.value ) ).toBe(
                            data.omitWheres ? [ 1, 3 ] : [ 1, 2, 3 ]
                        );
                    }
                );
            }

            for ( var useCTE in [ false, true ] ) {
                it(
                    title = "copies just the new level and reuses attached descendants (CTE=#useCTE#)",
                    data = { useCTE: useCTE },
                    body = function( data ) {
                        var child = new qb.models.Query.QueryBuilder(
                            grammar = new qb.models.Grammars.PostgresGrammar()
                        ).from( "items" );
                        for ( var level = 1; level <= 19; level++ ) {
                            var owner = child.newQuery().from( "items" );
                            if ( data.useCTE ) {
                                owner.with( "seed#level#", child );
                            } else {
                                owner.whereExists( child );
                            }
                            var attached = descendant( owner, data.useCTE );
                            expect( attached ).notToBeSameInstanceAs( child );
                            expect( descendant( owner.clone(), data.useCTE ) ).toBeSameInstanceAs( attached );
                            if ( level > 1 ) {
                                expect( descendant( attached, data.useCTE ) ).toBeSameInstanceAs(
                                    descendant( child, data.useCTE )
                                );
                            }
                            child = owner;
                        }
                    }
                );
            }
        } );
    }

    private any function descendant( required any builder, required boolean useCTE ) {
        return arguments.useCTE ? arguments.builder.getCommonTables()[ 1 ].query : arguments.builder.getWheres()[ 1 ].query;
    }

}
