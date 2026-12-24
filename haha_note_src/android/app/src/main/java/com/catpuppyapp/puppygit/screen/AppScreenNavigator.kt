package com.catpuppyapp.puppygit.screen

import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.material3.DrawerValue
import androidx.compose.material3.rememberDrawerState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.navigation.compose.NavHost
import androidx.navigation.compose.composable
import com.catpuppyapp.puppygit.constants.Cons
import com.catpuppyapp.puppygit.constants.LineNum
import com.catpuppyapp.puppygit.screen.shared.CommitListFrom
import com.catpuppyapp.puppygit.screen.shared.DiffFromScreen
import com.catpuppyapp.puppygit.screen.shared.FileChooserType
import com.catpuppyapp.puppygit.screen.shared.IntentHandler
import com.catpuppyapp.puppygit.settings.SettingsUtil
import com.catpuppyapp.puppygit.utils.AppModel
import com.catpuppyapp.puppygit.utils.cache.NaviCache

@Composable
fun AppScreenNavigator() {
    //初始化compose相关变量
    AppModel.init_3()

    //上面初始化成功，这里才能获取到navController
    val navController =AppModel.navController

//    val startScreen = Cons.selectedItem_Repos
    //初始启动页面的子页面（Repos/Files之类的）
//    val currentHomeScreen = rememberSaveable{ mutableIntStateOf(Cons.selectedItem_Repos) }
    val currentHomeScreen = rememberSaveable{ mutableIntStateOf(SettingsUtil.obtainLastQuitHomeScreen()) }
    val drawerState = rememberDrawerState(initialValue = DrawerValue.Closed)

//    val scope = ComposeHelper.getCoroutineScope()

//    val homeTopBarScrollBehavior = AppModel.homeTopBarScrollBehavior
    val editorPageLastFilePath = rememberSaveable { mutableStateOf("")}

    val repoPageListState = rememberLazyListState()
//    val filePageListState = StateUtil.getRememberLazyListState()
    //网上拷贝的声称能记住滚动状态的lazyColumn listState，实际上，没有用，我记得默认的listState是能记住的，现在不能记住，可能是bug
//    val repoPageListState = rememberForeverLazyListState("repo")
//    val filePageListState = rememberForeverLazyListState("file")
    //好像lazyColumn用不了这个，只有Column能用
//    val reposPageScrollState = rememberScrollState()
//    val filesPageScrollState = rememberScrollState()

//    val haptic = LocalHapticFeedback.current


    //x 20240419 已实现) 改成记住上次退出屏幕从配置文件读取
    val navStartScreen = Cons.nav_HomeScreen;

    val gotNewIntent = rememberSaveable { IntentHandler.gotNewIntent }

    //TODO 添加一级页面的数据，编辑器打开的文件列表，都存到state里，并提供一个setter，
    // setter会更新内存里的数据和数据库里的数据，setter参考currentPage的setCurrentPage()，
    // 所有需要使用一级页面数据的页面都使用这里创建的state，并调用相同的setter更新数据，
    // 这样，数据更新后不需传递，其他compose也能拿到最新的数据，只有当依赖某信息显示页面且这
    // 个信息是一次性的时候才在路由里传数据，例如需要用户id来显示某用户的信息，这种情况，就在路由url里传id

    NavHost(navController = navController, startDestination = navStartScreen) {
        composable(Cons.nav_HomeScreen) {
            HomeScreen(drawerState, currentHomeScreen, repoPageListState, editorPageLastFilePath)
        }

        composable(Cons.nav_SubPageEditor+"/{goToLine}/{initMergeMode}/{initReadOnly}/{filePathKey}") {
            val filePathKey = it.arguments?.getString("filePathKey") ?: ""

            SubPageEditor(

                goToLine = try {
                    val l = it.arguments?.getString("goToLine") ?: ""
                    l.toInt()
                }catch (e:Exception) {
                    LineNum.lastPosition
                },
                initMergeMode = it.arguments?.getString("initMergeMode") == "1",  //传1开启mergeMode，否则关闭
                initReadOnly = it.arguments?.getString("initReadOnly") == "1",  //传1开启read only，否则关闭
                editorPageLastFilePath = editorPageLastFilePath,
                filePathKey = filePathKey,
                naviUp = {
                    navController.navigateUp()
                    NaviCache.del(filePathKey)
                },
            )
        }


        composable(Cons.nav_FileChooserScreen+"/{type}") {
            FileChooserScreen (
                //不要用getInt()，会报错，妈的，什么狗屁api
                type = FileChooserType.fromCode(it.arguments!!.getString("type")!!)!!,
                naviUp = {
                    navController.navigateUp()
                },
            )
        }

    }

    LaunchedEffect(gotNewIntent.value) {
        IntentHandler.requireHandleNewIntent()
    }
}
