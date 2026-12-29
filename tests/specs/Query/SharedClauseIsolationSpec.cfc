component extends="testbox.system.BaseSpec" {

    function run() {
        describe( "shared clause isolation", function() {
            var attachments = {
                exists: ( owner, child ) => owner.whereExists( child ),
                inSub: ( owner, child ) => owner.whereIn( "id", child ),
                sub: ( owner, child ) => owner.where( "id", "=", child ),
                nullSub: ( owner, child ) => owner.whereNull( child ),
                betweenStart: ( owner, child ) => owner.whereBetween( "id", child, 5 ),
                betweenEnd: ( owner, child ) => owner.whereBetween( "id", 1, child ),
                orderSub: ( owner, child ) => owner.orderBySub( child ),
                subSelect: ( owner, child ) => owner.subSelect( "score", child ),
                union: ( owner, child ) => owner.union( child ),
                cte: ( owner, child ) => owner.with( "seed", child ),
                nested: ( owner, child ) => isClosure( child ) ? owner.where( child ) : owner.addNestedWhereQuery(
                    child
                ),
                joinSubquery: ( owner, child ) => owner.join( "details", ( clause ) => clause.whereExists( child ) )
            };
            for ( var kind in attachments ) {
                it(
                    title = "isolates #kind# after later builder calls",
                    data = { kind: kind, attach: attachments[ kind ] },
                    body = function( data ) {
                        var mutations = getMutations();
                        for ( var operation in mutations ) {
                            try {
                                checkIsolation( data.kind, data.attach, mutations[ operation ] );
                            } catch ( any error ) {
                                fail( "#data.kind# / #operation# - #error.message#" );
                            }
                        }
                    }
                );
            }

            it( "isolates caller-owned IN lists and complex parameter values", function() {
                var ids = [ 1, 2 ];
                var paramValue = { value: 3, cfsqltype: "INTEGER" };
                var child = newBuilder()
                    .from( "items" )
                    .whereIn( "id", ids )
                    .where( "score", paramValue );
                var owner = newBuilder().from( "accounts" ).whereExists( child );
                var original = state( owner );
                ids.append( 4 );
                paramValue.value = 5;
                expect( state( owner ) ).toBe( original );
                expect( owner.getWheres()[ 1 ].query.getWheres()[ 2 ].value.value ).toBe( 3 );
            } );

            it( "leaves the source intact after exists and grouped pagination", function() {
                var grammar = getMockBox().createMock( "qb.models.Grammars.SqlServerGrammar" ).init();
                grammar.$( "runQuery", queryNew( "aggregate", "integer", [ { aggregate: 2 } ] ) );
                var source = new qb.models.Query.QueryBuilder( grammar = grammar )
                    .from( "items AS i" )
                    .select( "i.id" )
                    .where( "i.active", 1 )
                    .groupBy( "i.id" )
                    .orderBy( "i.id" )
                    .forPage( 1, 25 );
                var original = state( source );
                source.exists( toSQL = true );
                expect( state( source ) ).toBe( original );
                source.paginate( 1, 25 );
                expect( state( source ) ).toBe( original );
                source.withAlias( "changed" ).withAlias( "i" );
                expect( state( source ) ).toBe( original );
            } );
        } );
    }

    private function newBuilder() {
        return new qb.models.Query.QueryBuilder( grammar = new qb.models.Grammars.SqlServerGrammar() );
    }

    private string function state( required any builder ) {
        return arguments.builder.toSQL() & serializeJSON( arguments.builder.getBindings() );
    }

    private void function checkIsolation( required string kind, required any attach, required any mutate ) {
        var saved = {};
        var mode = arguments.kind;
        var first = newBuilder().from( "accounts AS a" );
        var second = first.newQuery().from( "accounts AS a" );
        var closureOwner = first.newQuery().from( "accounts AS a" );
        arguments.attach( closureOwner, function( child ) {
            saved.query = child;
            configureChild( child, mode );
        } );
        var closureState = state( closureOwner );
        arguments.mutate( saved.query );
        expect( state( closureOwner ) ).toBe( closureState, "saved callback builder changed its owner" );

        var child = first.newQuery();
        configureChild( child, mode );
        arguments.attach( first, child );
        arguments.attach( second, child );
        var original = state( first );
        var originalChild = state( child );
        arguments.mutate( second );
        expect( state( child ) ).toBe( originalChild, "owner changed its child" );
        expect( state( first ) ).toBe( original, "owner changed the other owner" );
        arguments.mutate( child );
        expect( state( first ) ).toBe( original, "child changed its owner" );
        arguments.mutate( first.clone() );
        expect( state( first ) ).toBe( original, "clone changed its source" );
    }

    private void function configureChild( required any child, required string mode ) {
        if ( arguments.mode == "nested" ) {
            arguments.child
                .from( "accounts AS a" )
                .where( "a.x", 1 )
                .orWhere( "a.y", 2 );
            return;
        }
        arguments.child
            .from( "items AS b" )
            .select( [ "b.id", "a.x" ] )
            .selectRaw( "? AS score", [ 5 ] )
            .where( "b.x", 1 )
            .whereColumn( "b.i", "a.i" )
            .whereIn( "b.k", [ 1, 2 ] )
            .whereBetween( "b.q", 1, 2 )
            .whereExists( ( sub ) => sub
                .from( "c" )
                .whereColumn( "c.b", "b.id" )
                .whereColumn( "c.a", "a.id" ) )
            .join( "j", ( clause ) => clause.on( "j.b", "b.id" ).where( "j.v", 3 ) )
            .groupBy( "b.g" )
            .having( "b.g", ">", 4 );
        if ( arguments.mode != "union" ) {
            arguments.child.orderBy( "b.o" );
        }
    }

    private struct function getMutations() {
        return {
            where: ( q ) => q.where( "m", 9 ),
            whereNull: ( q ) => q.whereNull( "m" ),
            alias: ( q ) => q.withAlias( "changed" ),
            addSelect: ( q ) => q.addSelect( "m" ),
            select: ( q ) => q.select( "m" ),
            subSelect: ( q ) => q.subSelect( "m", ( sub ) => sub.from( "k" ).where( "p", 1 ) ),
            join: ( q ) => q.join( "m", "m.a", "b.a" ),
            groupBy: ( q ) => q.groupBy( "m" ),
            having: ( q ) => q.having( "m", 1 ),
            orderBy: ( q ) => q.orderBy( "m" ),
            clearOrders: ( q ) => q.clearOrders(),
            reorder: ( q ) => q.reorder( "m" ),
            limit: ( q ) => q.limit( 3 ),
            distinct: ( q ) => q.distinct(),
            union: ( q ) => q.union( ( sub ) => sub.from( "k" ) ),
            cte: ( q ) => q.with( "m", ( sub ) => sub.from( "k" ).where( "p", 1 ) ),
            scope: ( q ) => q.when( true, ( sub ) => sub.where( "m", 1 ).orWhere( "m", 2 ) ),
            reset: ( q ) => q.reset().from( "x" ),
            from: ( q ) => q.from( "other" ),
            joinWhere: ( q ) => q.getJoins().isEmpty() ? q : q.getJoins()[ 1 ].where( "m", 1 )
        };
    }

}
