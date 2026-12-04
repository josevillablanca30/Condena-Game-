extends SceneTree

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    if FileAccess.file_exists(SaveSystemV2.SAVE_PATH):
        push_error("Ejecutar con perfil temporal vacío.")
        quit(1)
        return
    var route := int(OS.get_environment("CONDENA_TEST_ROUTE"))
    assert(route in [0, 1, 2])
    assert(change_scene_to_file("res://src/combat/combat_scene.tscn") == OK)
    await process_frame
    await process_frame
    current_scene.start_button.pressed.emit()
    var visited: Array[int] = []
    var resumed := false
    var patio_played := false
    var talleres_played := false
    var lavaderos_played := false
    var celda_played := false
    var guaton_dialogue_seen := false
    var final_film_played := false
    var final_dialogue_seen := false
    var draw_retried := false
    while true:
        await process_frame
        var arena = current_scene
        if arena == null:
            continue
        var campaign: CondenaCampaign = arena.campaign_bridge.campaign
        var scene := campaign.scene_index
        if not visited.has(scene):
            visited.append(scene)
        if scene == 9:
            assert(visited == [0,1,2,3,4,5,6,7,8,9])
            assert(campaign.completed_fights == [0,1,2])
            assert(patio_played and talleres_played and lavaderos_played and resumed and celda_played and guaton_dialogue_seen)
            assert(final_film_played and final_dialogue_seen)
            assert(campaign.reputation == [-5,10,0][route])
            assert(campaign.moral_consequences()[["aliado_joven","pierde_moralidad","respeto_por_miedo"][route]])
            assert(campaign.choices["flaco"] == ["A","B","C"][route])
            assert(draw_retried)
            break
        var story: CondenaStoryScreen = arena.story_screen
        if story.visible:
            if story.film.is_playing():
                if scene == 3:
                    assert(not patio_played)
                    assert(story.film.stream.resource_path == "res://assets/cinematics/04_patio.ogv")
                    assert(not story.panel.visible)
                    await story.film.finished
                    await process_frame
                    assert(story.panel.visible and not story.film.visible)
                    assert(story.dialogue_label.text == CondenaChapterOneScript.lines_for(3)[0]["text"])
                    patio_played = true
                elif scene == 4:
                    assert(not talleres_played)
                    assert(story.film.stream.resource_path == "res://assets/cinematics/05_talleres.ogv")
                    assert(not story.panel.visible and not story.waiting_for_choice)
                    await story.film.finished
                    await process_frame
                    assert(story.panel.visible and not story.film.visible)
                    assert(story.dialogue_label.text == CondenaChapterOneScript.lines_for(4)[0]["text"])
                    talleres_played = true
                elif scene == 5:
                    assert(not lavaderos_played and not campaign.choices.has("joven"))
                    assert(story.film.stream.resource_path == "res://assets/cinematics/06_lavaderos.ogv")
                    assert(not story.panel.visible and not story.waiting_for_choice)
                    await story.film.finished
                    await process_frame
                    assert(story.panel.visible and not story.film.visible)
                    assert(not campaign.choices.has("joven") and story.waiting_for_choice)
                    lavaderos_played = true
                elif scene == 6:
                    assert(not celda_played)
                    assert(story.film.stream.resource_path == "res://assets/cinematics/07_celda.ogv")
                    assert(not story.panel.visible)
                    await story.film.finished
                    await process_frame
                    assert(story.panel.visible and not story.film.visible)
                    assert(story.dialogue_label.text == CondenaChapterOneScript.lines_for(6)[0]["text"])
                    celda_played = true
                elif scene == 8:
                    assert(not final_film_played)
                    assert(story.film.stream.resource_path == "res://assets/cinematics/09_patio.ogv")
                    assert(not story.panel.visible)
                    await story.film.finished
                    await process_frame
                    assert(story.panel.visible and not story.film.visible)
                    assert(story.dialogue_label.text == CondenaChapterOneScript.lines_for(8)[0]["text"])
                    final_film_played = true
                else:
                    await story.film.finished
            elif story.waiting_for_choice:
                if scene == 4:
                    assert(talleres_played)
                    assert(story.speaker_label.text == "EL FLACO")
                    assert(story.dialogue_label.text == CondenaChapterOneScript.lines_for(4)[1]["text"])
                    assert(story.choices_box.get_child_count() == 3)
                if scene == 5:
                    assert(lavaderos_played and not campaign.choices.has("joven"))
                    assert(story.choices_box.get_child_count() == 3)
                story.choices_box.get_child(route).pressed.emit()
                if scene == 5 and not resumed:
                    resumed = true
                    arena.pause_screen.open()
                    arena.pause_screen.menu.get_child(-1).pressed.emit()
                    await process_frame
                    await process_frame
                    current_scene.start_button.pressed.emit()
                    await process_frame
                    assert(current_scene.campaign_bridge.campaign.choices["joven"] == ["A","B","C"][route])
                    assert(not current_scene.story_screen.film.is_playing())
                    assert(not current_scene.story_screen.waiting_for_choice)
            else:
                if scene == 6 and story.speaker_label.text == "EL GUATÓN":
                    assert(celda_played)
                    assert(story.dialogue_label.text == CondenaChapterOneScript.lines_for(6)[1]["text"])
                    guaton_dialogue_seen = true
                if scene == 8 and story.dialogue_label.text == "¿Por qué nadie te molesta a ti?":
                    assert(final_film_played)
                    assert(story.speaker_label.text == "PROTAGONISTA")
                    final_dialogue_seen = true
                story.next_button.pressed.emit()
        elif arena.selection.visible:
            arena.selection.layout.get_child(-1).pressed.emit()
        elif arena.match_over:
            assert(arena.continue_chapter)
            arena.restart_button.pressed.emit()
        elif arena.match_started:
            var index := campaign.current_fight_index()
            assert(arena.chico.fighter_name == ["EL CHICO","EL FLACO","PRESO GRANDE"][index])
            assert(arena.combat_ai.is_physics_processing())
            arena.combat_ai.set_physics_process(false)
            # Fijar salud y distancia sólo para comprobar ambas salidas por impacto real.
            await create_timer(0.8).timeout
            if not draw_retried:
                # El empate debe conservar el punto de guardado y volver al selector.
                arena.hacker.health = arena.hacker.max_health
                arena.chico.health = arena.chico.max_health
                arena.elapsed_seconds = arena.ROUND_LIMIT_SECONDS
                await process_frame
                await process_frame
                assert(arena.match_result == "EMPATE" and not arena.continue_chapter)
                assert(not campaign.completed_fights.has(index))
                arena.restart_button.pressed.emit()
                await process_frame
                await process_frame
                assert(current_scene.selection.visible)
                assert(current_scene.campaign_bridge.campaign.scene_index == scene)
                draw_retried = true
                continue
            var win := (index + route) % 2 == 0
            var attacker: CondenaFighter = arena.hacker if win else arena.chico
            var defender: CondenaFighter = attacker.opponent
            defender.health = 1.0
            defender.position.x = attacker.position.x + (65 if win else -65)
            await physics_frame
            await physics_frame
            attacker.basic_attack()
            arena.pause_screen.open()
            var elapsed: float = arena.elapsed_seconds
            await create_timer(0.45).timeout
            assert(defender.health == 1 and arena.elapsed_seconds == elapsed)
            arena.pause_screen.close()
            await create_timer(0.45).timeout
            assert(arena.match_over and campaign.choices["fight_%d_won" % index] == win)
            arena.restart_button.pressed.emit()
    print("FULL CHAPTER OK route ", route, " scenes ", visited)
    quit()
